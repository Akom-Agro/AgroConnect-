-- V4-33 (lot 106) : pas de reversement tant que l'acheteur peut encore réclamer (marché et ventes groupées).
-- Contrôle CÔTÉ SERVEUR sur tous les chemins : le passage à « verse » est refusé pendant deposit_config.claim_hours
-- après la livraison (ou la réception), sauf si une réclamation existe déjà pour la commande (elle a alors été
-- ouverte, et le reversement n'est possible qu'après la décision de l'administrateur).
-- Une avance conservée (commande jamais livrée) n'est pas concernée. Idempotent, aucune suppression.

create or replace function public.guard_payout_claim_window() returns trigger
language plpgsql security definer set search_path to 'public' as $f$
declare start_at timestamptz; hrs int;
begin
  if new.payout_status = 'verse' and old.payout_status is distinct from 'verse' then
    start_at := coalesce(new.delivered_at, new.received_at);
    if start_at is null then return new; end if;
    select claim_hours into hrs from public.deposit_config where id = 1;
    hrs := coalesce(hrs, 24);
    if now() <= start_at + make_interval(hours => hrs)
       and not exists (select 1 from public.order_claims where kind = tg_argv[0] and order_id = new.id) then
      raise exception 'Reversement possible après le % (heure du Cameroun). L''acheteur peut encore réclamer',
        to_char((start_at + make_interval(hours => hrs)) at time zone 'Africa/Douala', 'DD/MM "à" HH24"h"MI');
    end if;
  end if;
  return new;
end $f$;
revoke execute on function public.guard_payout_claim_window() from public, anon, authenticated;

create or replace trigger b_guard_payout_claim before update of payout_status on public.market_orders
  for each row execute function public.guard_payout_claim_window('market');
create or replace trigger b_guard_payout_claim before update of payout_status on public.coop_orders
  for each row execute function public.guard_payout_claim_window('coop');
