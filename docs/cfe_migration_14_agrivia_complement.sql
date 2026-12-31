-- CFE — migration cfe_14 : DULYAGRIVIA — complément d'avance (appels d'offres).
-- Projet corson-finance-engine (pas AgroConnect). Additive. Idempotente. APPLIQUÉE le 31/12/2026 après essai en transaction annulée.
-- AVANT application, relire sur la base en ligne : cfe_traiter_evenement (doit être identique à cfe_13),
-- la contrainte éventuelle sur evenements_recus.type, puis essai à blanc en transaction annulée.
-- APRÈS application : sur AgroConnect, exécuter  select public.cfe_activer_complements();
-- Sans cette migration les comptes restent équilibrés : la vente impute seulement l'avance reçue.

-- Complément reçu : même écriture que l'avance, ajouté à l'avance détenue.
create or replace function public._cfe_avance_complement(e public.evenements_recus) returns text[]
language plpgsql security definer set search_path = '' as $$
declare d jsonb := e.donnees; ref text := d->>'reference_interne'; a public.avances_cfe;
  m bigint := public._cfe_entier(d->>'montant_fcfa'); j uuid := gen_random_uuid();
begin
  if ref is null or m is null or m <= 0 then return array['non_traitable','champs_invalides']; end if;
  if coalesce(d->>'devise','') <> 'XAF' then return array['non_traitable','devise_non_geree']; end if;
  -- La vente est arrivée avant le complément : elle a déjà compté tout l'encaissement.
  if exists (select 1 from public.ventes_boutique_cfe where plateforme = e.plateforme and reference_interne = ref) then return array['traite','couvert_par_la_vente']; end if;
  select * into a from public.avances_cfe where plateforme = e.plateforme and reference_interne = ref for update;
  if a.id is null then return array['en_attente','avance_non_recue']; end if;
  if a.statut = 'rendue' then return array['traite','deja_rendue']; end if;
  if a.statut = 'imputee' then return array['traite','couvert_par_la_vente']; end if;
  insert into public.ecritures (plateforme, journal_id, evenement_id, compte_id, sens, montant_fcfa, libelle) values
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'CLEARING_ENCAISSE',null), 'D', m, 'Complément d''avance encaissé ' || ref),
    (e.plateforme, j, e.id, public._cfe_compte(e.plateforme,'AVANCE_CLIENT',a.acheteur_ref), 'C', m, 'Complément dû à l''acheteur ' || ref);
  update public.avances_cfe set montant_fcfa = montant_fcfa + m where id = a.id;
  return array['traite','ok'];
end $$;
revoke execute on function public._cfe_avance_complement(public.evenements_recus) from public, anon, authenticated;

-- Aiguillage : identique à cfe_13 + 1 type (order_deposit_topup).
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
      when 'order_deposit_topup' then public._cfe_avance_complement(e)
      when 'order_deposit_refunded' then public._cfe_avance_rendue(e)
      else array['non_traitable','type_inconnu'] end;
  exception when others then v := array['erreur', left(sqlerrm, 200)];
  end;
  update public.evenements_recus set statut = v[1], detail = v[2], traite_le = now() where id = p_id;
  return v[1];
end $$;
