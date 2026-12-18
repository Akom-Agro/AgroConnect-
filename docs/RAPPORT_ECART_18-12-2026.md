# Rapport d'écart — exigences vs état réel (18/12/2026)
Format demandé par le dossier unique §23 : FAIT / PARTIEL / BLOQUÉ. « FAIT » = vérifié (test en base, test du promoteur ou lecture du code) ; sinon PARTIEL.

Sources relues : cahier des charges v1 et v2, dossier maître V4, dossier unique de corrections, rapport d'audit du 14/11, notes du comité technique, notes de calculs, CLAUDE.md, base AgroConnect, fonctions serveur.
**Document du CFE (Corson Finance NG) : introuvable** (ni dans les fichiers, ni dans les autres conversations). Aucune exigence CFE n'est donc prise en compte ici.

| Exigence | Statut | Détail / reste à faire |
|---|---|---|
| Rôles et RLS (producteur, ouvrier, acheteur, comité, admin) | FAIT | 61 tables, RLS partout ; tests A/B réels du 18/12 conformes (voir RAPPORT_TESTS_V4_7_V4_8) |
| Faille lecture publique des codes ouvrier | FAIT | corrigée le 18/12 (V4-7) |
| Admins délégués à permissions granulaires | PARTIEL | rôle admin existe ; permissions fines par module non vérifiées |
| Vitrine publique sans compte | FAIT | testée par le promoteur |
| Marché : brouillon → validation → publication, historique | PARTIEL | modération et historique en base ; tous les statuts du dossier §4 non vérifiés un par un |
| Appels d'offres + ventes groupées | FAIT | testés ; « appel à participation avec preuve de commande externe » : PARTIEL |
| Carte : polygone, surface, GPS, itinéraire | FAIT | testé |
| AgroDoctor : caméra + galerie + historique | FAIT | analyse IA réelle : BLOQUÉ (clé Anthropic à fournir ; budget plafonné à décider) |
| Paiement PRO réel | PARTIEL | Notch Pay sandbox validé (via « Vérifier mon paiement ») ; webhook jamais reçu ; clés LIVE à fournir ; ouverture publique fermée (live_enabled=false) |
| Paiement simulé désactivé | FAIT | sim_enabled=false |
| Prestataires Flutterwave / CinetPay (dossier §7) | PARTIEL | seul Notch Pay branché ; l'adaptateur multi-prestataires reste à écrire si vous le voulez |
| Commission configurable et historisée | PARTIEL | tables commission_config / referral_commission_config présentes ; application aux ventes à vérifier |
| Parrainage anti-fraude | PARTIEL | délai de validation en base ; tests de fraude (comptes multiples) non faits |
| Intrants : conseils + catalogue | FAIT | commande / panier : non fait (lot dédié) |
| Matériel agricole (catalogue admin) | PARTIEL | à vérifier dans le catalogue central |
| Fournisseurs / prospection B2B | PARTIEL | table partners présente, 0 ligne, pas d'écran de prospection |
| Financements | PARTIEL | affichage OK ; formulaire de demande de mise en relation : non fait |
| Communauté : signalement + modération | FAIT | file de signalements super admin ; sanctions graduées : non |
| Comité 10-15 membres | PARTIEL | écran de gestion fait ; membres réels à nommer par le promoteur |
| Règles agronomiques validées | BLOQUÉ | dépend du comité (cycles, doses, délais, produits interdits : 2 seulement) |
| Journal d'audit | PARTIEL | alimenté (10 lignes) pour comptes, comité, export ; paiements/validations d'annonces à compléter |
| Export / suppression de données | FAIT (code et base) | livré le 18/12 (V4-8), interface à confirmer à l'écran |
| CGU, confidentialité, cookies | BLOQUÉ | textes juridiques à rédiger et faire relire par un conseil (loi camerounaise n°2024/017) |
| SMTP / récupération e-mail (Brevo) | BLOQUÉ | réglage dans Supabase > Authentication ; domaine d'envoi à valider |
| Mots de passe compromis | BLOQUÉ | exige le plan Pro de Supabase |
| MFA admin, anti-robot | BLOQUÉ | MFA à activer côté Supabase ; CAPTCHA à choisir |
| Sauvegardes testées | BLOQUÉ | plan gratuit : pas de sauvegarde automatique ; solution de repli possible : export SQL manuel régulier |
| PWA / hors ligne | PARTIEL | manifeste présent ; pas de service worker testé |
| Mode facile, pictogrammes, voix | PARTIEL | à concevoir (V4-5) |
| Élevage avancé | PARTIEL | troupeaux et santé de base |
| Multi-pays (config pays, devises, règles) | PARTIEL | pays figé ; pas de table de configuration pays |
| Purge des données de démonstration | PARTIEL | fonction prête ; à lancer avant l'ouverture publique, sur décision du promoteur |
| Nettoyage ferme du compte acheteur (M9) | PARTIEL | décision du promoteur |
| Raccordement au CFE (Corson Finance NG) | BLOQUÉ | document manquant |
