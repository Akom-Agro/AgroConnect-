# Revue de sécurité des écrans du comité (lot 71, 21/12/2026)
Périmètre : Comité technique → Revue, Candidatures ; fonctions committee_apply / withdraw / vote / close / review / set_cycle ; tables committee_members, committee_candidates, committee_votes, content_reviews.

## Conformes (relu)
- 6 fonctions SECURITY DEFINER avec search_path fixé ; exécution refusée au public non connecté (anon).
- committee_review / set_cycle : membre du comité seulement ; motif obligatoire hors approbation ; 200 éléments max.
- committee_close : super administrateur seulement ; majorité, refus certain, tous votés ou 14 jours ; plafond 15 ; audit écrit.
- Lecture des votes et des revues : admin / comité seulement ; le candidat ne voit pas les votes.
- Écrans committeereview.tsx / committeevote.tsx : aucun dangerouslySetInnerHTML ni innerHTML ; textes affichés en texte brut.

## Défaut corrigé
- La règle committee_members_admin_write laissait tout administrateur (pas seulement le super admin) ajouter ou retirer un membre directement, contournant le vote et le plafond de 15. Latent : un seul compte admin existe (super admin).
- Correctif appliqué : écriture réservée au super admin (is_super_admin) + déclencheur de plafond à 15. Migration : docs/migration_v4_21_comite_membres_super_admin.sql.

## Limites honnêtes
- Vérification faite par relecture des définitions et des règles en base ; pas de nouveau test de rôles en transaction pour ce correctif (aucun compte admin simple n'existe pour le simuler).
- Le comité reste 3 comptes dont 2 de test ; le contrôle « autre membre » est contournable avec plusieurs comptes d'une même personne.

## Complément (même jour) : fonction serveur committee-members
- Même contournement par la fonction : un administrateur simple pouvait créer, réinitialiser ou retirer un membre du comité. Corrigé : réservé au super administrateur (déployée v10).
- Cette version corrige aussi le générateur de mot de passe provisoire : la v9 en ligne n'avait pas de symbole, donc la création d'un membre aurait échoué (même cause que le lot 24).
