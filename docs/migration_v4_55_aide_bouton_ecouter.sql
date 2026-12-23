-- Lot duly-137 : le bouton « Écouter » passe en haut de l'écran ; la réponse de l'aide ne dit plus « en bas à droite ».
-- Appliqué le 23/12/2026. Idempotent.
update public.help_entries
   set answer = 'Touchez le bouton vert 🔊 « Écouter » : la page est lue à voix haute (en français). Touchez de nouveau pour arrêter. Pour dicter une remarque, utilisez le bouton « Dicter » sous le champ de texte.'
 where question = 'Comment faire lire l''écran à voix haute ?';
