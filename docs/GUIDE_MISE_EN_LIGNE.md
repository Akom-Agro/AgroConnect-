# Guide de mise en ligne publique — DulyAgrivia (19/12/2026)

Tout se fait depuis le téléphone, dans les tableaux de bord GitHub, Cloudflare, Supabase et Notch Pay. Ne jamais envoyer une clé secrète dans une conversation : on la saisit soi-même dans le tableau de bord concerné.

## 0. État actuel (vérifié)
- Site : https://agrivia.corsonservices.com (Cloudflare Workers, HTTPS automatique, mise en ligne à chaque fusion de pull request dans `main`).
- Base : Supabase AgroConnect (plan gratuit : 2 projets actifs au maximum ; ne pas laisser le projet en pause).
- Paiement réel : fermé (`live_enabled=false`), activé EN DERNIER avec le lancement commun.

## 1. Hébergeur (Cloudflare) — à contrôler
1. Cloudflare → Workers et Pages → `dulyagrivia` → Paramètres → Variables : `VITE_SUPABASE_URL` et `VITE_SUPABASE_ANON_KEY` présentes (clé publique « anon » seulement, JAMAIS la clé « service_role »).
2. Domaines : `agrivia.corsonservices.com` actif, certificat « Actif ». SSL/TLS → mode « Complet (strict) », « Toujours utiliser HTTPS » activé.
3. Supprimer l'ancien Worker `dulyahrovia` (nom erroné).
4. Critère de test : ouvrir le site en navigation privée → cadenas présent, la vitrine publique s'affiche.

## 2. Base (Supabase) — à contrôler
1. Authentication → URL Configuration : Site URL = `https://agrivia.corsonservices.com` ; Redirect URLs = `https://agrivia.corsonservices.com/**`.
2. Authentication → Providers → Email : protection contre les mots de passe compromis (offre Pro). Sans Pro : accepté, noté dans la revue.
3. Authentication → SMTP : brancher Brevo (e-mails d'inscription et de mot de passe oublié). Sans SMTP, la limite d'envoi du plan gratuit est très basse.
4. Sauvegardes : offre Pro = sauvegardes quotidiennes. Sans Pro : faire un export manuel avant l'ouverture (Database → Backups) et noter la date.
5. Secrets des fonctions serveur (Edge Functions → Secrets), saisis par vous seul : `NOTCHPAY_PUBLIC_KEY`, `NOTCHPAY_HASH`, `CFE_EVENTS_URL`, `CFE_SECRET_DULYAGRIVIA`, plus la clé Anthropic pour le diagnostic IA (en fin de projet).
6. Critère de test : connexion d'un compte test, déconnexion, « mot de passe oublié » reçu par e-mail.

## 3. Données avant ouverture (dans cet ordre, EN DERNIER)
1. Nommer le vrai comité technique (Comité technique → Membres) et retirer les comptes de test.
2. Faire valider par le comité les règles, fiches maladie et fiches culture (tout est « non validé » aujourd'hui) ; suspendre les 4 règles de démonstration de la tomate.
3. Changer les mots de passe provisoires restants.
4. Administration → « Supprimer la démonstration » (purge des lignes DÉMO).
5. Contrôle : 0 ligne `is_demo` dans les tables concernées.

## 4. Paiement réel (EN DERNIER, lancement commun)
1. Notch Pay : passer en clés LIVE, saisir les secrets dans Supabase.
2. Enregistrer l'adresse du webhook côté Notch Pay : `https://iexwjycgqmwodmuxfjqd.supabase.co/functions/v1/notchpay-webhook` (événements de paiement terminé / échoué / remboursé cochés).
3. Faire UN paiement réel de faible montant, confirmer : paiement « successful », compte passé PRO, ligne dans le journal d'audit. Tester aussi un paiement échoué et un remboursement.
4. Seulement ensuite : `payment_gateway_config.live_enabled=true`.
5. Activer côté CFE la plateforme DULYAGRIVIA et l'interrupteur d'envoi (décision du modèle A/B et de la commission requise avant).

## 5. Contrôles finaux (avant d'annoncer)
- Conseiller de sécurité Supabase : seules les 3 alertes connues et acceptées (fonctions d'aide RLS, totaux coopérative publics, mots de passe compromis).
- Revue des 5 failles principales (docs/REVUE_5_FAILLES_LOT37.md) : relire et mettre à jour.
- Tests par rôle sur de vrais comptes : producteur, acheteur, ouvrier (champs assignés), admin.
- Textes juridiques (CGU, confidentialité) rédigés et affichés.
- Retour arrière : en cas de problème, dans GitHub rétablir la fusion précédente (Revert de la pull request) ; Cloudflare reconstruit seul.
