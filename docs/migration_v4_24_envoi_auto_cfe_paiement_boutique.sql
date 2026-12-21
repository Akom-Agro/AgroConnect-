-- V4-24 (lot 82) — Envoi AUTOMATIQUE des faits au CFE + paiement en ligne de la boutique (Notch Pay)
-- Additif et idempotent. Aucun secret ici : le jeton interne est GÉNÉRÉ dans la base et jamais affiché.

-- 1) Extensions nécessaires à l'envoi automatique
create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron;

-- 2) Jeton interne (lisible par personne côté client : RLS activée, aucune politique, aucun droit)
create table if not exists public.cfe_auto_secret (
  id int primary key default 1 check (id = 1),
  token text not null default encode(gen_random_bytes(32), 'hex'),
  created_at timestamptz not null default now()
);
insert into public.cfe_auto_secret (id) values (1) on conflict (id) do nothing;
alter table public.cfe_auto_secret enable row level security;
revoke all on public.cfe_auto_secret from anon, authenticated;

-- 3) Déclenche la fonction d'envoi (asynchrone). Ne bloque jamais l'opération d'origine.
create or replace function public.cfe_kick() returns void language plpgsql security definer set search_path = public, extensions as $$
declare t text; on_ boolean;
begin
  select envoi_actif into on_ from public.cfe_config where id = 1;
  if not coalesce(on_, false) then return; end if;
  select token into t from public.cfe_auto_secret where id = 1;
  perform net.http_post(
    url := 'https://iexwjycgqmwodmuxfjqd.supabase.co/functions/v1/cfe-sender',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-auto-token', t),
    body := '{"auto":true}'::jsonb,
    timeout_milliseconds := 20000);
exception when others then
  raise warning 'cfe_kick: %', sqlerrm;
end $$;
revoke execute on function public.cfe_kick() from public, anon, authenticated;

-- 4) Envoi immédiat à chaque nouveau fait
create or replace function public.cfe_outbox_after_insert() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.cfe_kick();
  return null;
exception when others then
  raise warning 'cfe_outbox_after_insert: %', sqlerrm;
  return null;
end $$;
revoke execute on function public.cfe_outbox_after_insert() from public, anon, authenticated;
drop trigger if exists z_cfe_outbox_kick on public.cfe_outbox;
create trigger z_cfe_outbox_kick after insert on public.cfe_outbox for each statement execute function public.cfe_outbox_after_insert();

-- 5) Filet de sécurité : toutes les minutes, relance s'il reste des faits à envoyer ou en échec (moins de 10 essais)
create or replace function public.cfe_retry_pending() returns void language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.cfe_outbox where status in ('a_envoyer','echec') and attempts < 10) then
    perform public.cfe_kick();
  end if;
end $$;
revoke execute on function public.cfe_retry_pending() from public, anon, authenticated;
do $$ begin
  perform cron.unschedule('cfe-retry-pending') where exists (select 1 from cron.job where jobname = 'cfe-retry-pending');
  perform cron.schedule('cfe-retry-pending', '* * * * *', 'select public.cfe_retry_pending()');
exception when others then raise warning 'cron: %', sqlerrm; end $$;

-- 6) Paiements en ligne de la boutique (table séparée : ne touche JAMAIS à l'abonnement PRO)
create table if not exists public.shop_payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.shop_orders(id),
  user_id uuid not null references public.profiles(id),
  provider text not null default 'notchpay' check (provider = 'notchpay'),
  amount bigint not null check (amount > 0),
  currency text not null default 'XAF',
  provider_reference text,
  status text not null default 'pending' check (status in ('pending','successful','failed','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists shop_payments_order_idx on public.shop_payments(order_id);
create unique index if not exists shop_payments_ref_uidx on public.shop_payments(provider_reference) where provider_reference is not null;
alter table public.shop_payments enable row level security;
revoke all on public.shop_payments from anon, authenticated;
grant select on public.shop_payments to authenticated;
drop policy if exists shop_payments_select on public.shop_payments;
create policy shop_payments_select on public.shop_payments for select to authenticated using (user_id = auth.uid() or public.is_admin());

-- 7) Passage « payée » par le SERVEUR (appelé seulement par l'Edge Function avec la clé de service)
create or replace function public.shop_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text language plpgsql security definer set search_path = public as $$
declare o public.shop_orders;
begin
  select * into o from public.shop_orders where id = p_order for update;
  if o.id is null then return 'introuvable'; end if;
  if o.payment_status = 'paye' then return 'deja_paye'; end if;
  if o.status <> 'cree' then return 'etat_incompatible'; end if;
  if o.gross_amount <> p_amount then return 'montant_different'; end if;
  if p_ref is null or char_length(btrim(p_ref)) < 4 then return 'reference_invalide'; end if;
  update public.shop_orders set status = 'paye', payment_status = 'paye', payment_reference = left(btrim(p_ref), 120), paid_at = now(), updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details) values (null, 'shop_paid_online', 'shop_orders', o.id, jsonb_build_object('reference', p_ref, 'amount', p_amount));
  return 'ok';
end $$;
revoke execute on function public.shop_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.shop_mark_paid_system(uuid, text, bigint) to service_role;
