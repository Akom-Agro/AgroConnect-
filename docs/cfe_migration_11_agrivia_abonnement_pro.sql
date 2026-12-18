-- CFE — migration cfe_11 : plateforme DULYAGRIVIA, abonnement PRO (paiement confirmé / remboursé).
-- À APPLIQUER SUR LE PROJET corson-finance-engine (pas sur AgroConnect). Additive. Idempotente.
-- La plateforme est créée INACTIVE : tant qu'elle n'est pas activée, cfe_ingerer refuse ses événements (plateforme_inconnue).
-- Périmètre volontairement limité : seuls les 2 faits dont les règles sont claires (art. 21 du cahier). Ventes et parrainage : en attente des décisions du promoteur.

insert into public.plateformes (code, nom, actif) values ('DULYAGRIVIA', 'DulyAgrivia', false) on conflict (code) do nothing;


-- Le plan comptable du CFE limite les codes de compte (comptes_code_check) : on AJOUTE PRODUIT_ABONNEMENT_PRO, sans retirer aucun code existant.
alter table public.comptes drop constraint if exists comptes_code_check;
alter table public.comptes add constraint comptes_code_check check (code = any (array['CLEARING_ENCAISSE','DU_LABO','DU_PRELEVEUR','PRODUIT_COMMISSION','PRODUIT_FRAIS_DOMICILE','CHARGE_PRELEVEUR','CAISSE_INTERVENANT','PRODUIT_TRANSPORT','TRESORERIE','PRODUIT_ABONNEMENT_PRO']));

create table if not exists public.abonnements_cfe (
  id bigint generated always as identity primary key,
  plateforme text not null references public.plateformes(code),
  reference_interne text not null check (char_length(reference_interne) between 1 and 80),
  utilisateur_ref text not null check (char_length(utilisateur_ref) between 1 and 80),
  periode text not null check (periode in ('monthly','annual')),
  montant_fcfa bigint not null check (montant_fcfa > 0),
  journal_id uuid not null,
  evenement_id uuid not null,
  statut text not null default 'confirme' check (statut in ('confirme','rembourse')),
  rembourse_journal_id uuid,
  cree_le timestamptz not null default now(),
  unique (plateforme, reference_interne)
);
alter table public.abonnements_cfe enable row level security;
revoke all on public.abonnements_cfe from anon, authenticated;

create or replace function public._cfe_abonnement(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; usr text := d->>'utilisateur_ref'; per text := d->>'periode';
  montant bigint; j uuid := gen_random_uuid();
begin
  if ref is null or usr is null or per not in ('monthly','annual') then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  if (d->>'montant_fcfa') !~ '^[0-9]{1,12}$' then return array['non_traitable','montant_invalide']; end if;
  montant := (d->>'montant_fcfa')::bigint;
  if montant <= 0 then return array['non_traitable','montant_invalide']; end if;
  if exists (select 1 from public.abonnements_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','deja_comptabilise']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'D', montant, 'Abonnement PRO ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'PRODUIT_ABONNEMENT_PRO',null), 'C', montant, 'Produit abonnement PRO ' || ref);
  insert into public.abonnements_cfe (plateforme, reference_interne, utilisateur_ref, periode, montant_fcfa, journal_id, evenement_id)
  values (e.plateforme, ref, usr, per, montant, j, e.id);
  return array['traite','ok'];
end $$;

create or replace function public._cfe_abonnement_rembourse(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; a public.abonnements_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into a from public.abonnements_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if a.id is null then return array['en_attente','paiement_non_recu']; end if;
  if a.statut = 'rembourse' then return array['traite','deja_rembourse']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select plateforme, j, e.id, compte_id, case sens when 'D' then 'C' else 'D' end, montant_fcfa, 'Contrepassation ' || ref
  from public.ecritures where journal_id = a.journal_id;
  update public.abonnements_cfe set statut = 'rembourse', rembourse_journal_id = j where id = a.id;
  return array['traite','ok'];
end $$;
revoke execute on function public._cfe_abonnement(public.evenements_recus), public._cfe_abonnement_rembourse(public.evenements_recus) from public, anon, authenticated;

-- Aiguillage : identique à l'existant (types Dorelle inchangés) + 2 types Agrivia.
create or replace function public.cfe_traiter_evenement(p_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare e public.evenements_recus; v text[];
begin
  select * into e from public.evenements_recus where id = p_id for update;
  if e.id is null then raise exception 'evenement_inconnu'; end if;
  if e.statut in ('traite','non_traitable') then return e.statut; end if;
  begin
    v := case e.type
      when 'paiement_en_ligne_confirme' then public._cfe_paiement(e)
      when 'mission_terminee' then public._cfe_mission(e)
      when 'paiement_rembourse' then public._cfe_remboursement(e)
      when 'supplement_paye' then public._cfe_supplement(e, false)
      when 'supplement_offert' then public._cfe_supplement(e, true)
      when 'supplement_rembourse' then public._cfe_supplement_rembourse(e)
      when 'reglement_paye' then public._cfe_reglement(e)
      when 'versement_especes_declare' then public._cfe_versement(e)
      when 'versement_especes_annule' then public._cfe_versement_annule(e)
      when 'pro_payment_confirmed' then public._cfe_abonnement(e)
      when 'pro_payment_refunded' then public._cfe_abonnement_rembourse(e)
      else array['non_traitable','type_inconnu'] end;
  exception when others then v := array['erreur', left(sqlerrm, 200)];
  end;
  update public.evenements_recus set statut = v[1], detail = v[2], traite_le = now() where id = p_id;
  return v[1];
end $$;
