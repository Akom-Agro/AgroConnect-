-- V4-32 (lot 105) : réclamation « produit abîmé » avec photo, commandes du marché et ventes groupées.
-- Règle : photo obligatoire, dans les 24 h après la livraison (deposit_config.claim_hours), commande payée,
-- reversement pas encore fait. La réclamation met la commande en litige (reversement retenu) ; l'administrateur
-- libère (réclamation refusée) ou rembourse (réclamation acceptée) avec les boutons existants.
-- Idempotent, aucune suppression.

alter table public.deposit_config add column if not exists claim_hours integer not null default 24
  check (claim_hours between 1 and 168);

create table if not exists public.order_claims (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('market','coop')),
  order_id uuid not null,
  buyer_id uuid not null,
  seller_id uuid not null,
  opened_by uuid not null,
  description text not null check (char_length(description) between 10 and 450),
  photo_path text not null unique,
  status text not null default 'ouverte' check (status in ('ouverte','acceptee','refusee')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  unique (kind, order_id)
);
alter table public.order_claims enable row level security;
revoke all on public.order_claims from anon, authenticated;
grant select on public.order_claims to authenticated;

do $p$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='order_claims' and policyname='order_claims_select') then
    create policy order_claims_select on public.order_claims for select to authenticated
      using (buyer_id = auth.uid() or seller_id = auth.uid() or opened_by = auth.uid() or public.is_admin());
  end if;
end $p$;

-- Photos : dépôt PRIVÉ. Pas de mise à jour possible ; suppression seulement tant qu'aucune réclamation n'utilise la photo.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('claim-photos', 'claim-photos', false, 3145728, array['image/jpeg'])
on conflict (id) do nothing;

do $p$ begin
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='claim_photos_insert') then
    create policy claim_photos_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'claim-photos' and (storage.foldername(name))[1] = auth.uid()::text
        and (public.is_admin()
             or exists (select 1 from public.market_orders m where m.buyer_id = auth.uid() and m.payment_status = 'paye')
             or exists (select 1 from public.coop_orders c where c.buyer_id = auth.uid() and c.payment_status = 'paye')));
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='claim_photos_select') then
    create policy claim_photos_select on storage.objects for select to authenticated
      using (bucket_id = 'claim-photos' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()
        or exists (select 1 from public.order_claims c where c.photo_path = objects.name and (c.seller_id = auth.uid() or c.buyer_id = auth.uid()))));
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='claim_photos_delete') then
    create policy claim_photos_delete on storage.objects for delete to authenticated
      using (bucket_id = 'claim-photos' and (storage.foldername(name))[1] = auth.uid()::text
        and not exists (select 1 from public.order_claims c where c.photo_path = objects.name));
  end if;
end $p$;

create or replace function public.order_claim_open(p_kind text, p_order uuid, p_description text, p_photo_path text)
returns uuid language plpgsql security definer set search_path to 'public' as $f$
declare uid uuid := auth.uid(); adm boolean := coalesce(public.is_admin(), false); tbl text; o jsonb;
  d text := btrim(coalesce(p_description, '')); hrs int; start_at timestamptz; cid uuid;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  if p_kind = 'market' then tbl := 'market_orders'; elsif p_kind = 'coop' then tbl := 'coop_orders';
  else raise exception 'Action inconnue'; end if;
  execute format('select to_jsonb(t) from public.%I t where id = $1 for update', tbl) into o using p_order;
  if o is null or not (coalesce((o->>'buyer_id')::uuid = uid, false) or adm) then raise exception 'Commande introuvable'; end if;
  if char_length(d) < 10 or char_length(d) > 450 then raise exception 'Décrivez le problème (10 à 450 caractères)'; end if;
  if exists (select 1 from public.order_claims where kind = p_kind and order_id = p_order) then
    raise exception 'Une réclamation existe déjà pour cette commande'; end if;
  if o->>'payment_status' <> 'paye' or o->>'status' not in ('expediee','livree','recue','litige') then
    raise exception 'Réclamation possible seulement sur une commande payée, expédiée ou livrée'; end if;
  if o->>'payout_status' = 'verse' then raise exception 'Le producteur a déjà été payé : contactez l''équipe DulyAgrivia'; end if;
  select claim_hours into hrs from public.deposit_config where id = 1;
  hrs := coalesce(hrs, 24);
  start_at := coalesce((o->>'delivered_at')::timestamptz, (o->>'received_at')::timestamptz);
  if start_at is not null and now() > start_at + make_interval(hours => hrs) then
    raise exception 'Le délai de réclamation de % h après la livraison est dépassé', hrs; end if;
  if p_photo_path is null or p_photo_path !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$' or split_part(p_photo_path, '/', 1) <> uid::text
     or not exists (select 1 from storage.objects where bucket_id = 'claim-photos' and name = p_photo_path) then
    raise exception 'Photo obligatoire'; end if;
  insert into public.order_claims(kind, order_id, buyer_id, seller_id, opened_by, description, photo_path)
  values (p_kind, p_order, (o->>'buyer_id')::uuid, (o->>'seller_id')::uuid, uid, d, p_photo_path) returning id into cid;
  execute format('update public.%I set status = ''litige'', dispute_note = coalesce(dispute_note, $2), payout_status = ''retenu'', updated_at = now() where id = $1', tbl)
    using p_order, 'Produit abîmé : ' || d;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (uid, 'claim_open', tbl, p_order, jsonb_build_object('claim_id', cid));
  return cid;
end $f$;
revoke execute on function public.order_claim_open(text, uuid, text, text) from public, anon;
grant execute on function public.order_claim_open(text, uuid, text, text) to authenticated;

-- La décision de l'administrateur sur le litige clôt la réclamation.
create or replace function public.close_order_claim() returns trigger
language plpgsql security definer set search_path to 'public' as $f$
begin
  if old.status = 'litige' and new.status in ('recue','remboursee') then
    update public.order_claims set status = case when new.status = 'remboursee' then 'acceptee' else 'refusee' end, decided_at = now()
    where kind = tg_argv[0] and order_id = new.id and status = 'ouverte';
  end if;
  return new;
end $f$;
revoke execute on function public.close_order_claim() from public, anon, authenticated;

create or replace trigger x_close_claim after update of status on public.market_orders
  for each row execute function public.close_order_claim('market');
create or replace trigger x_close_claim after update of status on public.coop_orders
  for each row execute function public.close_order_claim('coop');
