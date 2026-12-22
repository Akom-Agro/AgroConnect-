-- V4-35 (lot 108) : aucune commande ne doit demander un paiement en ligne sous le minimum du prestataire.
-- Notch Pay indique 100 XAF minimum pour MTN et Orange au Cameroun. Contrôle à la création de la commande
-- (déclencheur différé, donc après le calcul des montants). Les commandes existantes ne sont pas touchées.

alter table public.deposit_config add column if not exists min_payment bigint not null default 100 check (min_payment >= 0);

create or replace function public.guard_order_min_payment() returns trigger
language plpgsql security definer set search_path = public as $$
declare o jsonb; mini bigint; gross bigint; dep bigint;
begin
  execute format('select to_jsonb(t) from public.%I t where t.id = $1', tg_table_name) into o using new.id;
  if o is null then return null; end if;
  select coalesce(max(min_payment), 100) into mini from public.deposit_config;
  gross := (o->>'gross_amount')::bigint;
  dep := coalesce((o->>'deposit_amount')::bigint, 0);
  if gross < mini or (dep > 0 and (dep < mini or (gross > dep and gross - dep < mini))) then
    raise exception 'Montant trop faible. Chaque paiement en ligne doit être d''au moins % FCFA, augmentez la quantité', mini;
  end if;
  return null;
end $$;
revoke execute on function public.guard_order_min_payment() from public, anon, authenticated;

drop trigger if exists order_min_payment on public.shop_orders;
create constraint trigger order_min_payment after insert on public.shop_orders
  deferrable initially deferred for each row execute function public.guard_order_min_payment();
drop trigger if exists order_min_payment on public.market_orders;
create constraint trigger order_min_payment after insert on public.market_orders
  deferrable initially deferred for each row execute function public.guard_order_min_payment();
drop trigger if exists order_min_payment on public.coop_orders;
create constraint trigger order_min_payment after insert on public.coop_orders
  deferrable initially deferred for each row execute function public.guard_order_min_payment();
