-- V4-36 (lot 109) : faits CFE pour les avances (reçue, rendue). Additif. ÉTEINT par défaut.
-- L'interrupteur cfe_config.avances_actif ne doit être allumé (select public.cfe_activer_avances();)
-- qu'APRÈS l'application de docs/cfe_migration_13_agrivia_avances.sql sur le CFE : sinon le CFE classe
-- définitivement ces faits « type_inconnu ».

alter table public.cfe_config add column if not exists avances_actif boolean not null default false;

alter table public.cfe_outbox drop constraint if exists cfe_outbox_event_type_check;
alter table public.cfe_outbox add constraint cfe_outbox_event_type_check check (event_type = any (array[
  'pro_payment_confirmed','pro_payment_refunded','shop_order_paid','shop_order_refunded','shop_payout_made',
  'sale_commission_due','sale_commission_paid','sale_commission_cancelled','order_deposit_paid','order_deposit_refunded']));

create or replace function public._cfe_payload_avance(p_order uuid, p_seller uuid, p_buyer uuid, p_amount bigint, p_origin text)
returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('reference_interne', p_order::text, 'partenaire_ref', p_seller::text, 'acheteur_ref', p_buyer::text,
    'montant_fcfa', p_amount::text, 'devise', 'XAF', 'origine', p_origin) $$;
revoke all on function public._cfe_payload_avance(uuid, uuid, uuid, bigint, text) from public, anon, authenticated;

create or replace function public.cfe_fait_avance() returns trigger language plpgsql security definer set search_path = public as $$
declare k text; orig text;
begin
  if tg_table_name = 'market_orders' then k := 'agrivia:market:' || new.id::text; orig := 'marche';
  else k := 'agrivia:coop:' || new.id::text; orig := 'groupee'; end if;
  if new.deposit_status = 'versee' and old.deposit_status is distinct from 'versee'
     and coalesce((select avances_actif from public.cfe_config where id = 1), false) then
    insert into public.cfe_outbox(event_type, payload, idempotency_key)
    values ('order_deposit_paid', public._cfe_payload_avance(new.id, new.seller_id, new.buyer_id, new.deposit_amount, orig), k || ':deposit')
    on conflict (idempotency_key) do nothing;
  end if;
  -- Avance rendue : envoyée seulement si sa réception avait été envoyée.
  if new.payment_status = 'rembourse' and old.payment_status = 'avance'
     and exists (select 1 from public.cfe_outbox where idempotency_key = k || ':deposit') then
    insert into public.cfe_outbox(event_type, payload, idempotency_key)
    values ('order_deposit_refunded', public._cfe_payload_avance(new.id, new.seller_id, new.buyer_id, new.deposit_amount, orig), k || ':deposit_refunded')
    on conflict (idempotency_key) do nothing;
  end if;
  return null;
exception when others then raise warning 'cfe_fait_avance: %', sqlerrm; return null;
end $$;
revoke all on function public.cfe_fait_avance() from public, anon, authenticated;
create or replace trigger z_cfe_fait_avance after update on public.market_orders for each row execute function public.cfe_fait_avance();
create or replace trigger z_cfe_fait_avance after update on public.coop_orders for each row execute function public.cfe_fait_avance();

-- Allumage (réservé à l'exécution en base) : allume et envoie les avances encore détenues.
create or replace function public.cfe_activer_avances() returns integer language plpgsql security definer set search_path = public as $$
declare a integer; b integer;
begin
  update public.cfe_config set avances_actif = true, updated_at = now() where id = 1;
  insert into public.cfe_outbox(event_type, payload, idempotency_key)
  select 'order_deposit_paid', public._cfe_payload_avance(id, seller_id, buyer_id, deposit_amount, 'marche'), 'agrivia:market:' || id::text || ':deposit'
  from public.market_orders where deposit_status = 'versee' on conflict (idempotency_key) do nothing;
  get diagnostics a = row_count;
  insert into public.cfe_outbox(event_type, payload, idempotency_key)
  select 'order_deposit_paid', public._cfe_payload_avance(id, seller_id, buyer_id, deposit_amount, 'groupee'), 'agrivia:coop:' || id::text || ':deposit'
  from public.coop_orders where deposit_status = 'versee' on conflict (idempotency_key) do nothing;
  get diagnostics b = row_count;
  return a + b;
end $$;
revoke all on function public.cfe_activer_avances() from public, anon, authenticated;
