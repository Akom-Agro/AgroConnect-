-- PURGE DES DONNÉES DE TEST DULYAGRIVIA DANS LE CFE (projet corson-finance-engine)
-- À exécuter UNE SEULE FOIS, juste avant l'ouverture publique, AVANT tout vrai paiement.
-- Les écritures et événements du CFE sont verrouillés par des déclencheurs (ecr_immuable, evt_immuable) :
-- le script les suspend le temps de la purge puis les RÉACTIVE. Il ne touche que la plateforme DULYAGRIVIA.
-- Conservés : la plateforme, ses comptes (PRODUIT_ABONNEMENT_PRO…), toutes les données des autres plateformes.
-- Essai à blanc réalisé le 21/12/2026 (annulé) : 2 écritures, 1 abonnement, 1 événement ; autres plateformes intactes.
-- ATTENTION : si un VRAI paiement est déjà arrivé, NE PAS exécuter (utiliser une écriture inverse à la place).
begin;
  alter table ecritures disable trigger ecr_immuable;
  alter table evenements_recus disable trigger evt_immuable;
  delete from ecritures      where plateforme = 'DULYAGRIVIA';
  delete from abonnements_cfe where plateforme = 'DULYAGRIVIA';
  do $$ begin if to_regclass('public.avances_cfe') is not null then delete from public.avances_cfe where plateforme = 'DULYAGRIVIA'; end if; end $$;
  delete from ventes_boutique_cfe     where plateforme = 'DULYAGRIVIA';
  delete from commissions_vente_cfe   where plateforme = 'DULYAGRIVIA';
  delete from paiements_cfe   where plateforme = 'DULYAGRIVIA';
  delete from reglements_cfe  where plateforme = 'DULYAGRIVIA';
  delete from remunerations   where plateforme = 'DULYAGRIVIA';
  delete from supplements_cfe where plateforme = 'DULYAGRIVIA';
  delete from versements_cfe  where plateforme = 'DULYAGRIVIA';
  delete from evenements_recus where plateforme = 'DULYAGRIVIA';
  alter table ecritures enable trigger ecr_immuable;
  alter table evenements_recus enable trigger evt_immuable;
commit;
-- Côté Agrivia (après la purge) : vider ou marquer le journal d'envoi de test :
--   delete from public.cfe_outbox where status = 'envoye';  -- (fait de test du 21/12/2026)
