-- CFE — migration cfe_13 : DULYAGRIVIA — avances sur commandes (reçue, rendue, imputée sur la vente).
-- À APPLIQUER SUR LE PROJET corson-finance-engine (pas sur AgroConnect). Additive. Idempotente. NON APPLIQUÉE au 22/12/2026.
-- AVANT application, relire sur la base en ligne : cfe_traiter_evenement, _cfe_compte, _cfe_boutique_paye, _cfe_boutique_rembourse,
-- la contrainte comptes_code_check, les contraintes de evenements_recus.type et la liste des types acceptés par la fonction « events ».
-- Si une version plus récente existe, y reporter ces ajouts. Puis essai à blanc en transaction annulée.
-- APRÈS application : sur AgroConnect, exécuter  select public.cfe_activer_avances();
-- Une avance n'est PAS un produit : c'est une somme due à l'acheteur tant que la vente n'est pas payée ou l'avance conservée.

alter table public.comptes drop constraint if exists comptes_code_check;
alter table public.comptes add constraint comptes_code_check check (code = any (array['CLEARING_ENCAISSE','DU_LABO','DU_PRELEVEUR','PRODUIT_COMMISSION','PRODUIT_FRAIS_DOMICILE','CHARGE_PRELEVEUR','CAISSE_INTERVENANT','PRODUIT_TRANSPORT','TRESORERIE','PRODUIT_ABONNEMENT_PRO','DU_PARTENAIRE','PRODUIT_COMMISSION_VENTE','CREANCE_COMMISSION','AVANCE_CLIENT']));

create table if not exists public.avances_cfe (
  id bigint generated always as identity primary key,
  plateforme text not null references public.plateformes(code),
  reference_interne text not null check (char_length(reference_interne) between 1 and 80),
  acheteur_ref text not null check (char_length(acheteur_ref) between 1 and 80),
  montant_fcfa bigint not null check (montant_fcfa > 0),
  journal_id uuid not null,
  evenement_id uuid not null,
  statut text not null default 'detenue' check (statut in ('detenue','imputee','rendue')),
  solde_journal_id uuid,
  cree_le timestamptz not null default now(),
  unique (plateforme, reference_interne)
);
alter table public.avances_cfe enable row level security;
revoke all on public.avances_cfe from anon, authenticated;

-- Avance reçue : Clearing (D) ; dû à l'acheteur au titre de l'avance (C)
create or replace function public._cfe_avance_recue(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; ach text := d->>'acheteur_ref';
  m bigint := public._cfe_entier(d->>'montant_fcfa'); j uuid := gen_random_uuid();
begin
  if ref is null or ach is null or m is null or m <= 0 then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  if exists (select 1 from public.avances_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','deja_comptabilise']; end if;
  -- La vente est arrivée avant l'avance : elle a déjà compté tout l'encaissement.
  if exists (select 1 from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','couvert_par_la_vente']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'D', m, 'Avance encaissée ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'AVANCE_CLIENT',ach), 'C', m, 'Avance due à l''acheteur ' || ref);
  insert into public.avances_cfe (plateforme, reference_interne, acheteur_ref, montant_fcfa, journal_id, evenement_id)
  values (e.plateforme, ref, ach, m, j, e.id);
  return array['traite','ok'];
end $$;

-- Avance rendue : contrepartie inverse
create or replace function public._cfe_avance_rendue(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; a public.avances_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into a from public.avances_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if a.id is null then return array['en_attente','avance_non_recue']; end if;
  if a.statut = 'rendue' then return array['traite','deja_rendue']; end if;
  if a.statut = 'imputee' then return array['en_attente','avance_deja_imputee_a_regulariser']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'AVANCE_CLIENT',a.acheteur_ref), 'D', a.montant_fcfa, 'Avance rendue ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'C', a.montant_fcfa, 'Sortie avance rendue ' || ref);
  update public.avances_cfe set statut = 'rendue', solde_journal_id = j where id = a.id;
  return array['traite','ok'];
end $$;

-- Vente payée : l'avance détenue est imputée, seul le reste entre en Clearing (même règle pour une avance conservée).
create or replace function public._cfe_boutique_paye(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; par text := d->>'partenaire_ref';
  brut bigint := public._cfe_entier(d->>'montant_fcfa'); com bigint := public._cfe_entier(d->>'commission_fcfa'); net bigint := public._cfe_entier(d->>'net_partenaire_fcfa');
  j uuid := gen_random_uuid(); a public.avances_cfe; av bigint := 0;
begin
  if ref is null or par is null or brut is null or com is null or net is null then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  if brut <= 0 or brut <> com + net then return array['non_traitable','montants_incoherents']; end if;
  if exists (select 1 from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','deja_comptabilise']; end if;
  select * into a from public.avances_cfe where plateforme = e.plateforme and reference_interne = ref and statut = 'detenue' for update;
  if a.id is not null then
    if a.montant_fcfa > brut then return array['non_traitable','avance_superieure_a_la_vente']; end if;
    av := a.montant_fcfa;
  end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select e.plateforme, j, e.id, public._cfe_compte(e.plateforme, x.code, x.tit), x.sens, x.montant, x.lib from (values
    ('AVANCE_CLIENT', a.acheteur_ref, 'D', av, 'Avance imputée ' || ref),
    ('CLEARING_ENCAISSE', null, 'D', brut - av, 'Boutique encaissée ' || ref),
    ('DU_PARTENAIRE', par, 'C', net, 'Dû au partenaire ' || ref),
    ('PRODUIT_COMMISSION_VENTE', null, 'C', com, 'Commission boutique ' || ref)
  ) as x(code, tit, sens, montant, lib) where x.montant > 0;
  insert into public.ventes_boutique_cfe (plateforme, reference_interne, partenaire_ref, montant_fcfa, commission_fcfa, net_partenaire_fcfa, journal_id, evenement_id)
  values (e.plateforme, ref, par, brut, com, net, j, e.id);
  if av > 0 then update public.avances_cfe set statut = 'imputee', solde_journal_id = j where id = a.id; end if;
  return array['traite','ok'];
end $$;

-- Remboursement d'une vente : contrepassation, puis l'avance imputée est rendue elle aussi.
create or replace function public._cfe_boutique_rembourse(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; v public.ventes_boutique_cfe; a public.avances_cfe; j uuid := gen_random_uuid(); j2 uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into v from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if v.id is null then return array['en_attente','paiement_non_recu']; end if;
  if v.statut = 'rembourse' then return array['traite','deja_rembourse']; end if;
  if v.reversement_journal_id is not null then return array['en_attente','reversement_deja_effectue_a_regulariser']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select plateforme, j, e.id, compte_id, case sens when 'D' then 'C' else 'D' end, montant_fcfa, 'Contrepassation ' || ref
  from public.ecritures where journal_id = v.journal_id;
  select * into a from public.avances_cfe where plateforme = e.plateforme and reference_interne = ref and statut = 'imputee' for update;
  if a.id is not null then
    insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
      (e.plateforme, j2, e.id, public._cfe_compte(e.plateforme,'AVANCE_CLIENT',a.acheteur_ref), 'D', a.montant_fcfa, 'Avance rendue ' || ref),
      (e.plateforme, j2, e.id, public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'C', a.montant_fcfa, 'Sortie avance rendue ' || ref);
    update public.avances_cfe set statut = 'rendue', solde_journal_id = j2 where id = a.id;
  end if;
  update public.ventes_boutique_cfe set statut = 'rembourse', rembourse_journal_id = j where id = v.id;
  return array['traite','ok'];
end $$;
revoke execute on function public._cfe_avance_recue(public.evenements_recus), public._cfe_avance_rendue(public.evenements_recus),
  public._cfe_boutique_paye(public.evenements_recus), public._cfe_boutique_rembourse(public.evenements_recus) from public, anon, authenticated;

-- Aiguillage : identique à cfe_12 + 2 types (avances).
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
      when 'shop_order_paid' then public._cfe_boutique_paye(e)
      when 'shop_payout_made' then public._cfe_boutique_reversement(e)
      when 'shop_order_refunded' then public._cfe_boutique_rembourse(e)
      when 'sale_commission_due' then public._cfe_commission_due(e)
      when 'sale_commission_paid' then public._cfe_commission_payee(e)
      when 'sale_commission_cancelled' then public._cfe_commission_annulee(e)
      when 'order_deposit_paid' then public._cfe_avance_recue(e)
      when 'order_deposit_refunded' then public._cfe_avance_rendue(e)
      else array['non_traitable','type_inconnu'] end;
  exception when others then v := array['erreur', left(sqlerrm, 200)];
  end;
  update public.evenements_recus set statut = v[1], detail = v[2], traite_le = now() where id = p_id;
  return v[1];
end $$;
