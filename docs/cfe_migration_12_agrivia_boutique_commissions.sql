-- CFE — migration cfe_12 : DULYAGRIVIA — ventes de la boutique (paiement, reversement au partenaire, remboursement)
-- et commissions des ventes directes (créance due / payée / annulée).
-- À APPLIQUER SUR LE PROJET corson-finance-engine (pas sur AgroConnect). Additive. Idempotente.
-- AVANT application : relire en base la définition ACTUELLE de cfe_traiter_evenement et de _cfe_compte (cette migration reprend
-- celles de cfe_11 ; si une migration plus récente les a changées, reporter les nouveaux types dans la version en ligne), puis
-- essai à blanc en transaction annulée (voir docs/RAPPORT_TESTS_V4_23.md).
-- Montants : entiers FCFA seulement (devise XAF). Le CFE recalcule les écritures ; Agrivia n'envoie que des faits.

alter table public.comptes drop constraint if exists comptes_code_check;
alter table public.comptes add constraint comptes_code_check check (code = any (array['CLEARING_ENCAISSE','DU_LABO','DU_PRELEVEUR','PRODUIT_COMMISSION','PRODUIT_FRAIS_DOMICILE','CHARGE_PRELEVEUR','CAISSE_INTERVENANT','PRODUIT_TRANSPORT','TRESORERIE','PRODUIT_ABONNEMENT_PRO','DU_PARTENAIRE','PRODUIT_COMMISSION_VENTE','CREANCE_COMMISSION']));

create table if not exists public.ventes_boutique_cfe (
  id bigint generated always as identity primary key,
  plateforme text not null references public.plateformes(code),
  reference_interne text not null check (char_length(reference_interne) between 1 and 80),
  partenaire_ref text not null check (char_length(partenaire_ref) between 1 and 80),
  montant_fcfa bigint not null check (montant_fcfa > 0),
  commission_fcfa bigint not null check (commission_fcfa >= 0),
  net_partenaire_fcfa bigint not null check (net_partenaire_fcfa >= 0),
  journal_id uuid not null,
  evenement_id uuid not null,
  statut text not null default 'paye' check (statut in ('paye','rembourse')),
  rembourse_journal_id uuid,
  reversement_journal_id uuid,
  reversement_reference text,
  cree_le timestamptz not null default now(),
  check (montant_fcfa = commission_fcfa + net_partenaire_fcfa),
  unique (plateforme, reference_interne)
);
create table if not exists public.commissions_vente_cfe (
  id bigint generated always as identity primary key,
  plateforme text not null references public.plateformes(code),
  reference_interne text not null check (char_length(reference_interne) between 1 and 80),
  vendeur_ref text not null check (char_length(vendeur_ref) between 1 and 80),
  montant_brut_fcfa bigint not null check (montant_brut_fcfa > 0),
  commission_fcfa bigint not null check (commission_fcfa > 0),
  journal_id uuid not null,
  evenement_id uuid not null,
  statut text not null default 'due' check (statut in ('due','payee','annulee')),
  paiement_journal_id uuid,
  annule_journal_id uuid,
  cree_le timestamptz not null default now(),
  unique (plateforme, reference_interne)
);
alter table public.ventes_boutique_cfe enable row level security;
alter table public.commissions_vente_cfe enable row level security;
revoke all on public.ventes_boutique_cfe, public.commissions_vente_cfe from anon, authenticated;

create or replace function public._cfe_entier(v text) returns bigint language sql immutable set search_path = '' as $$
  select case when v ~ '^[0-9]{1,12}$' then v::bigint else null end $$;

-- Boutique : commande payée -> Clearing (D) ; dû au partenaire (C) ; produit de commission (C)
create or replace function public._cfe_boutique_paye(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; par text := d->>'partenaire_ref';
  brut bigint := public._cfe_entier(d->>'montant_fcfa'); com bigint := public._cfe_entier(d->>'commission_fcfa'); net bigint := public._cfe_entier(d->>'net_partenaire_fcfa');
  j uuid := gen_random_uuid();
begin
  if ref is null or par is null or brut is null or com is null or net is null then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  if brut <= 0 or brut <> com + net then return array['non_traitable','montants_incoherents']; end if;
  if exists (select 1 from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','deja_comptabilise']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select e.plateforme, j, e.id, x.compte, x.sens, x.montant, x.lib from (values
    (public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'D', brut, 'Boutique encaissée ' || ref),
    (public._cfe_compte(e.plateforme,'DU_PARTENAIRE',par), 'C', net, 'Dû au partenaire ' || ref),
    (public._cfe_compte(e.plateforme,'PRODUIT_COMMISSION_VENTE',null), 'C', com, 'Commission boutique ' || ref)
  ) as x(compte, sens, montant, lib) where x.montant > 0;
  insert into public.ventes_boutique_cfe (plateforme, reference_interne, partenaire_ref, montant_fcfa, commission_fcfa, net_partenaire_fcfa, journal_id, evenement_id)
  values (e.plateforme, ref, par, brut, com, net, j, e.id);
  return array['traite','ok'];
end $$;

-- Reversement au partenaire (après réception confirmée ou décision) : Dû au partenaire (D) ; Trésorerie (C)
create or replace function public._cfe_boutique_reversement(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; v public.ventes_boutique_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into v from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if v.id is null then return array['en_attente','paiement_non_recu']; end if;
  if v.statut = 'rembourse' then return array['non_traitable','commande_remboursee']; end if;
  if v.reversement_journal_id is not null then return array['traite','deja_reverse']; end if;
  if v.net_partenaire_fcfa > 0 then
    insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
      (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'DU_PARTENAIRE',v.partenaire_ref), 'D', v.net_partenaire_fcfa, 'Reversement partenaire ' || ref),
      (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'TRESORERIE',null), 'C', v.net_partenaire_fcfa, 'Sortie de trésorerie reversement ' || ref);
  end if;
  update public.ventes_boutique_cfe set reversement_journal_id = j, reversement_reference = left(d->>'reference_reversement', 80) where id = v.id;
  return array['traite','ok'];
end $$;

-- Remboursement d'une commande : contrepassation, SEULEMENT si le partenaire n'a pas déjà été payé
create or replace function public._cfe_boutique_rembourse(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; v public.ventes_boutique_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into v from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if v.id is null then return array['en_attente','paiement_non_recu']; end if;
  if v.statut = 'rembourse' then return array['traite','deja_rembourse']; end if;
  if v.reversement_journal_id is not null then return array['en_attente','reversement_deja_effectue_a_regulariser']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select plateforme, j, e.id, compte_id, case sens when 'D' then 'C' else 'D' end, montant_fcfa, 'Contrepassation ' || ref
  from public.ecritures where journal_id = v.journal_id;
  update public.ventes_boutique_cfe set statut = 'rembourse', rembourse_journal_id = j where id = v.id;
  return array['traite','ok'];
end $$;

-- Vente directe (modèle B) : commission DUE = créance (pas d'encaissement). Créance (D) ; produit de commission (C)
create or replace function public._cfe_commission_due(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; ven text := d->>'vendeur_ref';
  brut bigint := public._cfe_entier(d->>'montant_brut_fcfa'); com bigint := public._cfe_entier(d->>'commission_fcfa'); j uuid := gen_random_uuid();
begin
  if ref is null or ven is null or brut is null or com is null then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  if com <= 0 or brut <= 0 or com > brut then return array['non_traitable','montants_incoherents']; end if;
  if exists (select 1 from public.commissions_vente_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','deja_comptabilise']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CREANCE_COMMISSION',ven), 'D', com, 'Commission due vente ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'PRODUIT_COMMISSION_VENTE',null), 'C', com, 'Produit commission vente ' || ref);
  insert into public.commissions_vente_cfe (plateforme, reference_interne, vendeur_ref, montant_brut_fcfa, commission_fcfa, journal_id, evenement_id)
  values (e.plateforme, ref, ven, brut, com, j, e.id);
  return array['traite','ok'];
end $$;

create or replace function public._cfe_commission_payee(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; c public.commissions_vente_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into c from public.commissions_vente_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if c.id is null then return array['en_attente','commission_non_recue']; end if;
  if c.statut = 'payee' then return array['traite','deja_payee']; end if;
  if c.statut = 'annulee' then return array['non_traitable','commission_annulee']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'TRESORERIE',null), 'D', c.commission_fcfa, 'Commission encaissée ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CREANCE_COMMISSION',c.vendeur_ref), 'C', c.commission_fcfa, 'Solde créance commission ' || ref);
  update public.commissions_vente_cfe set statut = 'payee', paiement_journal_id = j where id = c.id;
  return array['traite','ok'];
end $$;

create or replace function public._cfe_commission_annulee(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare ref text := e.donnees->>'reference_interne'; c public.commissions_vente_cfe; j uuid := gen_random_uuid();
begin
  if ref is null then return array['non_traitable','champs_invalides']; end if;
  select * into c from public.commissions_vente_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if c.id is null then return array['en_attente','commission_non_recue']; end if;
  if c.statut = 'annulee' then return array['traite','deja_annulee']; end if;
  if c.statut = 'payee' then return array['en_attente','commission_deja_payee_a_regulariser']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle)
  select plateforme, j, e.id, compte_id, case sens when 'D' then 'C' else 'D' end, montant_fcfa, 'Contrepassation ' || ref
  from public.ecritures where journal_id = c.journal_id;
  update public.commissions_vente_cfe set statut = 'annulee', annule_journal_id = j where id = c.id;
  return array['traite','ok'];
end $$;
revoke execute on function public._cfe_entier(text), public._cfe_boutique_paye(public.evenements_recus), public._cfe_boutique_reversement(public.evenements_recus),
  public._cfe_boutique_rembourse(public.evenements_recus), public._cfe_commission_due(public.evenements_recus), public._cfe_commission_payee(public.evenements_recus),
  public._cfe_commission_annulee(public.evenements_recus) from public, anon, authenticated;

-- Aiguillage : identique à cfe_11 (types Dorelle et abonnement PRO inchangés) + 6 types Agrivia.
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
      else array['non_traitable','type_inconnu'] end;
  exception when others then v := array['erreur', left(sqlerrm, 200)];
  end;
  update public.evenements_recus set statut = v[1], detail = v[2], traite_le = now() where id = p_id;
  return v[1];
end $$;
