-- V4-48 : « Réception confirmée » (envoyée au vendeur) ne doit pas ressembler à une tâche.
-- Seul le texte change ; destinataires et déclencheurs inchangés. Idempotente.
do $m$
declare d text := pg_get_functiondef('public.notify_order_change'::regproc);
        ancien text := 'label || ''. Le reversement est à effectuer.''';
        nouveau text := 'label || ''. DulyAgrivia va vous reverser votre argent : vous n''''avez rien à faire.''';
begin
  if position(ancien in d) > 0 then
    execute replace(d, ancien, nouveau);
  end if;
end $m$;
