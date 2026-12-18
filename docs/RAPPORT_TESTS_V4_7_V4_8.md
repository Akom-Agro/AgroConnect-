# Rapport de tests — V4-7 et V4-8 (18/12/2026)

Méthode : sessions simulées en base avec les vrais comptes (3 producteurs, 2 ouvriers, 1 acheteur, 1 super admin), annulées ensuite (aucune donnée modifiée). Base AgroConnect restaurée le 18/12 après mise en pause (limite de 2 projets actifs du plan gratuit).

## Isolement entre comptes (A/B réel : producteur Donovan, sans ferme, contre producteur Dorelle, 3 fermes)
| Test | Résultat |
|---|---|
| Donovan lit fermes, champs, tâches, ouvriers, invitations, produits, traitements, diagnostics, paiements, ventes, stock, photos, notifications, avis, parrainage, journal d'audit de Dorelle | 0 ligne partout |
| Donovan modifie / supprime la ferme de Dorelle | 0 ligne touchée |
| Donovan crée un champ chez Dorelle | refusé (RLS) |
| Donovan se donne PRO / se donne le rôle super_admin | refusé (droit retiré) |
| Donovan exécute seed_demo_data, purge_demo_data, approve_due_referrals | refusé (« Réservé à l'administrateur ») |
| Donovan écrit dans audit_logs | refusé |
| Photos de diagnostic visibles par Donovan | 0 |
| Ouvrier : crée une ferme | refusé ; ne voit que sa ferme / son champ / ses tâches |
| Acheteur : lit tâches, ouvriers, paiements, ventes, troupeaux | 0 (voit 1 ferme : celle créée avant la règle du lot 16, cf. M9) |
| Anonyme : profils, fermes, champs, tâches, paiements, audit, diagnostics, ventes, ouvriers | 0 |
| Anonyme : seed_demo_data, sim_confirm_payment | refusé |

## V4-7 — FAILLE TROUVÉE ET CORRIGÉE
- **Constat** : la politique `worker_invites_code_check` autorisait tout visiteur NON connecté à lire les invitations ouvrier non utilisées (8 lignes visibles : code, ferme, nom, téléphone). Quelqu'un pouvant lire un code pouvait s'inscrire comme ouvrier de la ferme visée.
- **Correction** : politique supprimée (migration v4_7_worker_invites_anon_fermee). La validation du code se fait dans le déclencheur `handle_new_user` (SECURITY DEFINER), qui n'a pas besoin de cette lecture.
- **Preuves** : anonyme lit worker_invites = 0 ; le propriétaire voit toujours ses 11 invitations ; inscription par code testée (annulée) : rôle ouvrier, rattaché à la ferme, code marqué utilisé.

## V4-8 — Droits sur les données
| Test | Résultat |
|---|---|
| Export (producteur Dorelle) | 3 fermes, 1 champ, 6 tâches, 23 paiements ; aucune ferme d'un autre propriétaire |
| Export (producteur Donovan, sans données) | 0 ferme, 0 champ |
| Export par un anonyme | refusé |
| Demande de suppression par l'utilisateur | créée ; trace dans account_requests |
| Deuxième demande ouverte du même type | refusée (index unique) |
| Demande au nom d'un autre / avec statut « traitée » imposé | refusées |
| L'utilisateur modifie sa demande | 0 ligne |
| Donovan voit les demandes d'autrui | 0 |
| Admin voit et traite les demandes | oui |
| Anonyme lit les demandes | refusé |
| Compilation complète (vite build) | OK (71 modules) |

## Limites
- L'interface (boutons « Télécharger mes données », « Demander la suppression », liste admin) est compilée mais PAS testée à l'écran : à confirmer par le promoteur après déploiement.
- La suppression reste manuelle : l'admin traite la demande via « Gérer les comptes » ; un compte ayant des paiements ou des ventes est désactivé, pas supprimé (conservation légale de l'historique financier). Le texte juridique de conservation est à faire valider par un conseil.
