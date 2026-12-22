-- V4-29 (22/12/2026) : le montant d'une demande PRO est fixé par le serveur. Appliquée en base. Idempotente.
-- Avant : le navigateur envoyait le montant (et la commission de parrainage en dépend).
create or replace function public.guard_payment_amount() returns trigger language plpgsql security definer set search_path to 'public' as $fn$
declare pr record; pays text; intl boolean;
begin
  -- Fonctions serveur (aucun utilisateur connecté) : montant déjà calculé côté serveur.
  if auth.uid() is null then return new; end if;
  if new.purpose is distinct from 'abonnement_pro' then raise exception 'Objet de paiement non autorisé'; end if;
  if new.period is null or new.period not in ('mensuel','annuel') then raise exception 'Période invalide'; end if;
  select * into pr from public.pricing_config where id = 1;
  if pr.id is null then raise exception 'Tarif indisponible'; end if;
  if coalesce(public.is_super_admin(), false) then
    intl := new.currency = pr.currency_intl;
  else
    select translate(lower(trim(coalesce(country,''))), 'éèêàâîïôûùç', 'eeeaaiiouuc') into pays from public.profiles where id = auth.uid();
    intl := coalesce(pays,'') not in ('','cameroun','cameroon','gabon','congo','tchad','chad','centrafrique','republique centrafricaine','rca','guinee equatoriale','equatorial guinea');
  end if;
  new.amount := case when intl then case when new.period='mensuel' then pr.monthly_amount_intl else pr.annual_amount_intl end
                     else case when new.period='mensuel' then pr.monthly_amount else pr.annual_amount end end;
  new.currency := case when intl then pr.currency_intl else pr.currency end;
  return new;
end $fn$;

revoke all on function public.guard_payment_amount() from public, anon, authenticated;

create or replace trigger a_guard_payment_amount before insert on public.payment_intents
  for each row execute function public.guard_payment_amount();
