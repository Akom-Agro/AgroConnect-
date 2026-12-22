-- V4-37 : contrôle des faits financiers envoyés au CFE (lecture seule, super administrateur).
-- Compare les paiements, remboursements et reversements d'AgroConnect avec le journal cfe_outbox.
-- Le contrôle est à sens unique : il s'appuie sur la réponse du CFE enregistrée à l'envoi,
-- il ne lit pas la base du CFE. Aucune donnée n'est modifiée.
-- Les mouvements antérieurs au journal (avant le 18/12/2026) sont ignorés.
create or replace function public.cfe_controle() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  depuis constant timestamptz := timestamptz '2026-12-18 00:00:00+00';
  res jsonb;
  avances boolean;
  envoi boolean;
begin
  if not coalesce(public.is_super_admin(), false) then
    raise exception 'Réservé au super administrateur' using errcode = '42501';
  end if;
  select coalesce(envoi_actif, false), coalesce(avances_actif, false) into envoi, avances
    from public.cfe_config where id = 1;

  with commandes as (
    select 'shop' as prefixe, 'Boutique' as origine, id, gross_amount::numeric as total, null::numeric as avance,
           payment_status, payout_status, null::text as deposit_status, paid_at, updated_at, created_at
      from public.shop_orders
    union all
    select 'market', 'Marché', id, gross_amount::numeric, deposit_amount::numeric,
           payment_status, payout_status, deposit_status, paid_at, updated_at, created_at
      from public.market_orders
    union all
    select 'coop', 'Vente groupée', id, gross_amount::numeric, deposit_amount::numeric,
           payment_status, payout_status, deposit_status, paid_at, updated_at, created_at
      from public.coop_orders
  ),
  attendus as (
    -- Vente : payée en entier (même remboursée ensuite) ou avance conservée.
    select 'agrivia:' || prefixe || ':' || id || ':paid' as cle, origine, left(id::text, 8) as ref,
           case when deposit_status = 'conservee' then avance else total end as montant,
           'Vente' as quoi, coalesce(paid_at, updated_at, created_at) as quand
      from commandes
     where payment_status = 'paye'
        or deposit_status = 'conservee'
        or (payment_status = 'rembourse' and paid_at is not null)
    union all
    select 'agrivia:' || prefixe || ':' || id || ':refunded', origine, left(id::text, 8), total,
           'Remboursement', coalesce(updated_at, created_at)
      from commandes
     where payment_status = 'rembourse' and paid_at is not null and deposit_status is distinct from 'conservee'
    union all
    select 'agrivia:' || prefixe || ':' || id || ':payout', origine, left(id::text, 8), total,
           'Reversement', coalesce(updated_at, created_at)
      from commandes
     where payout_status = 'verse'
    union all
    select 'agrivia:' || prefixe || ':' || id || ':deposit', origine, left(id::text, 8), avance,
           'Avance reçue', coalesce(updated_at, created_at)
      from commandes
     where avances and deposit_status = 'versee'
    union all
    -- Avance rendue : attendue seulement si sa réception avait été envoyée.
    select 'agrivia:' || prefixe || ':' || id || ':deposit_refunded', origine, left(id::text, 8), avance,
           'Avance rendue', coalesce(updated_at, created_at)
      from commandes c
     where c.payment_status = 'rembourse' and c.paid_at is null
       and exists (select 1 from public.cfe_outbox o where o.idempotency_key = 'agrivia:' || c.prefixe || ':' || c.id || ':deposit')
    union all
    select 'agrivia:pro:' || id || ':' || status, 'Abonnement PRO', left(id::text, 8),
           case when upper(coalesce(currency, '')) in ('XAF', 'FCFA') then amount::numeric end,
           case status when 'successful' then 'Paiement' else 'Remboursement' end, coalesce(updated_at, created_at)
      from public.payment_intents
     where purpose = 'abonnement_pro' and status in ('successful', 'refunded')
    union all
    select 'agrivia:sale:' || s.id || ':' || e.suffixe, 'Commission directe', left(s.id::text, 8), round(s.commission_amount),
           e.quoi, s.created_at
      from public.sales s
      cross join lateral (values
        ('due', 'Commission due', s.status = 'confirmee'),
        ('paid', 'Commission payée', s.commission_status = 'payee'),
        ('cancelled', 'Commission annulée', s.status = 'annulee'
           and exists (select 1 from public.cfe_outbox o where o.idempotency_key = 'agrivia:sale:' || s.id || ':due'))
      ) as e(suffixe, quoi, vrai)
     where e.vrai and s.payment_mode = 'direct' and upper(coalesce(s.currency, '')) in ('FCFA', 'XAF')
       and round(s.commission_amount) > 0
  ),
  problemes as (
    select 'manquant' as type, a.origine, a.ref, a.montant, a.quoi || ' sans fait CFE' as detail, a.quand
      from attendus a
     where a.quand >= depuis
       and not exists (select 1 from public.cfe_outbox o where o.idempotency_key = a.cle)
    union all
    select case
             when o.status = 'echec' then 'echec'
             when o.status = 'a_envoyer' then 'bloque'
             else 'non_traite'
           end,
           o.event_type, left(coalesce(o.payload->>'reference_interne', o.id::text), 8),
           case when coalesce(o.payload->>'devise', 'XAF') = 'XAF' and o.payload->>'montant_fcfa' ~ '^[0-9]+(\.[0-9]+)?$'
                then (o.payload->>'montant_fcfa')::numeric end,
           case
             when o.status = 'echec' then 'Envoi en échec (' || o.attempts || ' essais) ' || left(coalesce(o.last_error, ''), 120)
             when o.status = 'a_envoyer' then 'En attente d''envoi depuis plus de 10 minutes'
             else 'Reçu par le CFE mais non traité (' || coalesce(nullif(o.cfe_statut, ''), 'réponse inconnue') || ')'
           end,
           o.created_at
      from public.cfe_outbox o
     where o.status = 'echec'
        or (o.status = 'a_envoyer' and o.created_at < now() - interval '10 minutes')
        or (o.status = 'envoye' and o.cfe_statut is distinct from 'traite')
  )
  select jsonb_build_object(
    'genere_le', now(),
    'envoi_actif', envoi,
    'avances_actif', avances,
    'total', (select count(*) from public.cfe_outbox),
    'traites', (select count(*) from public.cfe_outbox where status = 'envoye' and cfe_statut = 'traite'),
    'nb_problemes', (select count(*) from problemes),
    'problemes', coalesce((select jsonb_agg(to_jsonb(p) order by p.quand desc)
                             from (select * from problemes order by quand desc limit 50) p), '[]'::jsonb)
  ) into res;
  return res;
end $$;
revoke all on function public.cfe_controle() from public, anon;
grant execute on function public.cfe_controle() to authenticated;
