-- Lot 94 / V4-27 — Paiement en ligne des ventes groupées (additif, idempotent)
-- Modèle : un ACHETEUR commande des kg d'une offre groupée « validée », dans la limite des volumes engagés non encore vendus.
-- Prix, commission (scope 'groupee') et répartition entre producteurs engagés sont calculés par le SERVEUR.
-- Le vendeur (seller_id) = propriétaire de l'exploitation qui a créé l'offre (organisateur). Reversement : par le super admin, une seule référence.
create table if not exists public.coop_orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  offer_id uuid not null references public.cooperative_offers(id),
  product_name text not null,
  qty_kg numeric(14,2) not null check (qty_kg > 0),
  price_per_kg bigint not null check (price_per_kg > 0),
  status text not null default 'cree' check (status in ('cree','paye','expediee','livree','recue','litige','annulee','remboursee')),
  payment_status text not null default 'a_payer' check (payment_status in ('a_payer','paye','rembourse')),
  currency text not null default 'XAF',
  gross_amount bigint not null check (gross_amount > 0),
  commission_rate numeric not null default 0,
  commission_amount bigint not null default 0,
  seller_net bigint not null default 0,
  commission_rule_id uuid,
  delivery_address text not null, delivery_phone text not null, buyer_note text,
  payment_reference text, paid_at timestamptz, shipped_at timestamptz, delivered_at timestamptz, received_at timestamptz,
  payout_status text not null default 'non_du' check (payout_status in ('non_du','a_verser','verse','retenu')),
  payout_reference text, payout_at timestamptz, dispute_note text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists coop_orders_buyer_idx on public.coop_orders(buyer_id);
create index if not exists coop_orders_seller_idx on public.coop_orders(seller_id);
create index if not exists coop_orders_offer_idx on public.coop_orders(offer_id);

create table if not exists public.coop_order_shares (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.coop_orders(id) on delete cascade,
  farm_id uuid not null references public.farms(id),
  owner_id uuid not null references public.profiles(id),
  share_kg numeric(14,2) not null,
  gross_share bigint not null,
  commission_share bigint not null,
  net_share bigint not null
);
create index if not exists coop_order_shares_order_idx on public.coop_order_shares(order_id);
create index if not exists coop_order_shares_owner_idx on public.coop_order_shares(owner_id);

create table if not exists public.coop_payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.coop_orders(id),
  user_id uuid not null references public.profiles(id),
  provider text not null default 'notchpay',
  amount bigint not null check (amount > 0),
  currency text not null default 'XAF',
  provider_reference text,
  status text not null default 'pending' check (status in ('pending','successful','failed','cancelled')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists coop_payments_order_idx on public.coop_payments(order_id);

alter table public.coop_orders enable row level security;
alter table public.coop_order_shares enable row level security;
alter table public.coop_payments enable row level security;
revoke all on public.coop_orders, public.coop_order_shares, public.coop_payments from anon, authenticated;
grant select on public.coop_orders, public.coop_order_shares, public.coop_payments to authenticated;
drop policy if exists coop_orders_select on public.coop_orders;
create policy coop_orders_select on public.coop_orders for select to authenticated using (buyer_id = auth.uid() or seller_id = auth.uid() or public.is_admin());
drop policy if exists coop_order_shares_select on public.coop_order_shares;
create policy coop_order_shares_select on public.coop_order_shares for select to authenticated using (owner_id = auth.uid() or public.is_admin()
  or exists (select 1 from public.coop_orders o where o.id = order_id and (o.seller_id = auth.uid())));
drop policy if exists coop_payments_select on public.coop_payments;
create policy coop_payments_select on public.coop_payments for select to authenticated using (user_id = auth.uid() or public.is_admin());

-- Kilos encore vendables : engagements actifs − kilos déjà vendus ou réservés (commande non payée < 24 h).
create or replace function public._coop_kg_left(p_offer uuid) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce((select sum(volume_kg) from public.commitments where offer_id = p_offer and status = 'actif'), 0)
       - coalesce((select sum(qty_kg) from public.coop_orders where offer_id = p_offer
                   and (status in ('paye','expediee','livree','recue','litige') or (status = 'cree' and created_at > now() - interval '24 hours'))), 0);
$$;
create or replace function public.coop_kg_left(p_offer uuid) returns numeric language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null then null else public._coop_kg_left(p_offer) end;
$$;
revoke all on function public._coop_kg_left(uuid) from public, anon, authenticated;
revoke all on function public.coop_kg_left(uuid) from public, anon;
grant execute on function public.coop_kg_left(uuid) to authenticated;

create or replace function public.coop_place_order(p_offer uuid, p_kg numeric, p_address text, p_phone text, p_note text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); rl text; o public.cooperative_offers; seller uuid; kleft numeric; ppk bigint; gross bigint; rr record; ca bigint; oid uuid := gen_random_uuid(); nm text;
  tot numeric; r record; acc_g bigint := 0; acc_c bigint := 0; n int; i int := 0; sg bigint; sc bigint;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select role into rl from public.profiles where id = uid;
  if rl is null or rl = 'ouvrier' then raise exception 'Ce type de compte ne peut pas commander'; end if;
  if p_kg is null or p_kg < 1 or p_kg > 1000000 then raise exception 'Quantité invalide (1 kg minimum)'; end if;
  if char_length(coalesce(btrim(p_address),'')) < 5 or char_length(coalesce(btrim(p_phone),'')) < 6 then raise exception 'Adresse et téléphone de livraison obligatoires'; end if;
  select * into o from public.cooperative_offers where id = p_offer for update;
  if o.id is null or o.status <> 'validé' then raise exception 'Offre groupée indisponible (non validée)'; end if;
  select f.owner_id into seller from public.farms f where f.id = o.farm_id;
  if seller is null then raise exception 'Offre invalide'; end if;
  if seller = uid or exists (select 1 from public.commitments c join public.farms f on f.id = c.farm_id where c.offer_id = o.id and c.status = 'actif' and f.owner_id = uid) then
    raise exception 'Vous participez à cette vente groupée : vous ne pouvez pas l''acheter'; end if;
  ppk := round(o.price_per_kg);
  if ppk is null or ppk <= 0 then raise exception 'Prix invalide'; end if;
  kleft := public._coop_kg_left(o.id);
  if p_kg > kleft then raise exception 'Quantité insuffisante : % kg disponible(s)', kleft; end if;
  gross := round(ppk * p_kg);
  if gross <= 0 then raise exception 'Montant invalide'; end if;
  select * into rr from public.compute_commission_rate('groupee', null, seller, gross, current_date);
  ca := round(gross * rr.rate / 100.0);
  select coalesce(c.name, t.name, 'Vente groupée') into nm from (select 1) x left join public.crops c on c.id = o.crop_id left join public.livestock_types t on t.id = o.livestock_type_id;
  insert into public.coop_orders(id, buyer_id, seller_id, offer_id, product_name, qty_kg, price_per_kg, gross_amount, commission_rate, commission_amount, seller_net, commission_rule_id, delivery_address, delivery_phone, buyer_note)
  values (oid, uid, seller, o.id, left(nm, 200), p_kg, ppk, gross, rr.rate, ca, gross - ca, rr.rule_id, btrim(p_address), btrim(p_phone), nullif(btrim(coalesce(p_note,'')),''));
  -- Répartition au prorata des engagements actifs (le dernier producteur reçoit le reste des arrondis).
  select coalesce(sum(volume_kg),0), count(*) into tot, n from public.commitments where offer_id = o.id and status = 'actif';
  for r in select c.farm_id, c.volume_kg, f.owner_id from public.commitments c join public.farms f on f.id = c.farm_id where c.offer_id = o.id and c.status = 'actif' order by c.created_at, c.id loop
    i := i + 1;
    if i = n then sg := gross - acc_g; sc := ca - acc_c;
    else sg := round(gross * r.volume_kg / tot); sc := round(ca * r.volume_kg / tot); end if;
    acc_g := acc_g + sg; acc_c := acc_c + sc;
    insert into public.coop_order_shares(order_id, farm_id, owner_id, share_kg, gross_share, commission_share, net_share)
    values (oid, r.farm_id, r.owner_id, round(p_kg * r.volume_kg / tot, 2), sg, sc, sg - sc);
  end loop;
  return oid;
end $$;
revoke all on function public.coop_place_order(uuid, numeric, text, text, text) from public, anon;
grant execute on function public.coop_place_order(uuid, numeric, text, text, text) to authenticated;

create or replace function public.coop_order_action(p_order uuid, p_action text, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); o public.coop_orders; adm boolean := public.is_admin(); sadm boolean := public.is_super_admin(); note text := nullif(btrim(coalesce(p_note,'')),'');
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select * into o from public.coop_orders where id = p_order for update;
  if o.id is null or not (o.buyer_id = uid or o.seller_id = uid or adm) then raise exception 'Commande introuvable'; end if;
  if note is not null and char_length(note) > 500 then raise exception 'Note trop longue'; end if;
  if p_action = 'annuler' then
    if not (o.buyer_id = uid or adm) or o.status <> 'cree' then raise exception 'Annulation impossible'; end if;
    update public.coop_orders set status = 'annulee', updated_at = now() where id = o.id;
  elsif p_action = 'marquer_paye' then
    if not sadm or o.status <> 'cree' then raise exception 'Réservé au super administrateur, commande non payée uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du paiement obligatoire'; end if;
    update public.coop_orders set status = 'paye', payment_status = 'paye', payment_reference = note, paid_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'expedier' then
    if not (o.seller_id = uid or adm) or o.status <> 'paye' then raise exception 'Expédition impossible : commande non payée'; end if;
    update public.coop_orders set status = 'expediee', shipped_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'livree' then
    if not (o.seller_id = uid or adm) or o.status <> 'expediee' then raise exception 'Action impossible'; end if;
    update public.coop_orders set status = 'livree', delivered_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'recevoir' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Réception impossible'; end if;
    update public.coop_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'litige' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Litige impossible'; end if;
    if note is null or char_length(note) < 10 then raise exception 'Décrivez le problème (10 caractères minimum)'; end if;
    update public.coop_orders set status = 'litige', dispute_note = note, payout_status = 'retenu', updated_at = now() where id = o.id;
  elsif p_action = 'liberer' then
    if not adm or o.status <> 'litige' then raise exception 'Réservé à l''administrateur, commande en litige'; end if;
    update public.coop_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'rembourser' then
    if not sadm or o.payment_status <> 'paye' or o.payout_status = 'verse' then raise exception 'Remboursement impossible (non payée, ou reversement déjà fait)'; end if;
    update public.coop_orders set status = 'remboursee', payment_status = 'rembourse', payout_status = 'non_du', updated_at = now() where id = o.id;
  elsif p_action = 'marquer_verse' then
    if not sadm or o.payout_status <> 'a_verser' then raise exception 'Réservé au super administrateur, reversement à faire uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du reversement obligatoire'; end if;
    update public.coop_orders set payout_status = 'verse', payout_reference = note, payout_at = now(), updated_at = now() where id = o.id;
  else raise exception 'Action inconnue'; end if;
end $$;
revoke all on function public.coop_order_action(uuid, text, text) from public, anon;
grant execute on function public.coop_order_action(uuid, text, text) to authenticated;

create or replace function public.coop_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text
language plpgsql security definer set search_path = public as $$
declare o public.coop_orders;
begin
  select * into o from public.coop_orders where id = p_order for update;
  if o.id is null then return 'introuvable'; end if;
  if o.payment_status = 'paye' then return 'deja_paye'; end if;
  if o.status <> 'cree' then return 'etat_incompatible'; end if;
  if o.gross_amount <> p_amount then return 'montant_different'; end if;
  if p_ref is null or char_length(btrim(p_ref)) < 4 then return 'reference_invalide'; end if;
  update public.coop_orders set status = 'paye', payment_status = 'paye', payment_reference = left(btrim(p_ref), 120), paid_at = now(), updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details) values (null, 'coop_paid_online', 'coop_orders', o.id, jsonb_build_object('reference', p_ref, 'amount', p_amount));
  return 'ok';
end $$;
revoke all on function public.coop_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.coop_mark_paid_system(uuid, text, bigint) to service_role;

-- Faits financiers vers le CFE (mêmes types que la boutique/marché, origine « groupee »).
create or replace function public.cfe_fait_groupee() returns trigger language plpgsql security definer set search_path = public as $$
declare pl jsonb;
begin
  pl := jsonb_build_object('reference_interne', new.id::text, 'partenaire_ref', new.seller_id::text, 'acheteur_ref', new.buyer_id::text,
    'montant_fcfa', new.gross_amount::text, 'commission_fcfa', new.commission_amount::text, 'net_partenaire_fcfa', new.seller_net::text, 'devise', 'XAF', 'origine', 'groupee');
  if new.payment_status = 'paye' and old.payment_status is distinct from 'paye' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_paid', pl, 'agrivia:coop:' || new.id::text || ':paid') on conflict (idempotency_key) do nothing;
  end if;
  if new.payment_status = 'rembourse' and old.payment_status is distinct from 'rembourse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_refunded', pl, 'agrivia:coop:' || new.id::text || ':refunded') on conflict (idempotency_key) do nothing;
  end if;
  if new.payout_status = 'verse' and old.payout_status is distinct from 'verse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_payout_made', pl || jsonb_build_object('reference_reversement', new.payout_reference), 'agrivia:coop:' || new.id::text || ':payout') on conflict (idempotency_key) do nothing;
  end if;
  return null;
exception when others then raise warning 'cfe_fait_groupee: %', sqlerrm; return null;
end $$;
revoke all on function public.cfe_fait_groupee() from public, anon, authenticated;
drop trigger if exists z_cfe_fait_groupee on public.coop_orders;
create trigger z_cfe_fait_groupee after update on public.coop_orders for each row execute function public.cfe_fait_groupee();

-- Remboursement réel Notch Pay (fonction notchpay-refund) : journal des demandes
create table if not exists public.payment_refunds (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('shop','market','coop')),
  order_id uuid not null, payment_reference text not null, amount bigint not null check (amount > 0),
  status text not null default 'pending' check (status in ('pending','processing','complete','failed')),
  provider_refund_id text, error text, created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create unique index if not exists payment_refunds_active_uidx on public.payment_refunds(kind, order_id) where status in ('pending','processing','complete');
create index if not exists payment_refunds_order_idx on public.payment_refunds(kind, order_id);
alter table public.payment_refunds enable row level security;
revoke all on public.payment_refunds from anon, authenticated;
grant select on public.payment_refunds to authenticated;
drop policy if exists payment_refunds_select on public.payment_refunds;
create policy payment_refunds_select on public.payment_refunds for select to authenticated using (public.is_super_admin());
