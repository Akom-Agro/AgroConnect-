-- V4-63 (lot 145) : réponses de l'assistant d'aide après le regroupement Messages / Communauté / Votre avis.
-- Textes seulement (idempotent). Formulés pour être justes avant comme après la mise en ligne du lot.
update public.help_entries set updated_at = now(), answer =
 'Ouvrez « Messages » puis touchez « Écrire à DulyAgrivia » : nous pouvons vous répondre au même endroit. Ouvrier : utilisez « Votre avis ».'
 where question = 'Comment contacter l''équipe ?';
update public.help_entries set updated_at = now(), answer =
 'Vérifiez l''e-mail ou le numéro saisi et le mot de passe (touchez l''œil pour l''afficher). Ouvrier ou employé : utilisez l''onglet « Ouvrier / employé ». Si le problème continue, utilisez « Mot de passe oublié » ; un ouvrier demande un nouveau mot de passe à son exploitant.'
 where question = 'Je n''arrive pas à me connecter';
update public.help_entries set updated_at = now(), answer =
 'Après le paiement, revenez sur le site et touchez « Vérifier mon paiement » dans Mes commandes (ou dans PRO). La confirmation peut prendre quelques minutes. Gardez la référence du paiement et, si le problème persiste, écrivez à DulyAgrivia dans « Messages ».'
 where question = 'Mon paiement n''apparaît pas';
update public.help_entries set updated_at = now(), answer =
 'Dans « Communauté » (tapez « communauté » dans la barre de recherche) : posez une question, partagez un problème ou un conseil. Les autres producteurs répondent. Les messages ne sont pas modérés à l''avance : signalez avec 🚩 tout contenu inapproprié et ne partagez jamais de mot de passe.'
 where question = 'Où poser une question à d''autres agriculteurs ?';
