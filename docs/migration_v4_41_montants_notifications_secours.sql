-- V4-41 (lot 115, 23/12/2026) — idempotent.
-- 1. La notification « Reversement à effectuer » indiquait le total de la commande (ou l'avance entière) au lieu
--    du montant à envoyer, commission déduite.
-- 2. « Marquer payée (secours) » sur une commande à avance laissait « avance à payer » sur une commande payée.
-- Seules les lignes visées sont remplacées dans les fonctions en place ; la migration échoue si une ligne est absente.
do $migration$
declare
  d text; fn text; old text; new text;
begin
  d := pg_get_functiondef('public.notify_order_change()'::regprocedure);
  if position('FCFA à reverser' in d) = 0 then
    old := $a$label || ' : ' || amount || '.', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;$a$;
    new := $a$label || ' : ' || replace(to_char(coalesce((n->>'seller_net')::bigint, (n->>'partner_net')::bigint, new.gross_amount), 'FM999,999,999,990'), ',', ' ') || ' FCFA à reverser (commande de ' || amount || ', commission déduite).', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;$a$;
    if position(old in d) = 0 then raise exception 'notify_order_change : ligne « reçue » introuvable'; end if;
    d := replace(d, old, new);
    old := $a$label || ' : avance conservée de ' || dep || '.'$a$;
    new := $a$label || ' : ' || replace(to_char(coalesce((n->>'forfeit_net')::bigint, 0), 'FM999,999,999,990'), ',', ' ') || ' FCFA à reverser (avance conservée de ' || dep || ', commission déduite).'$a$;
    if position(old in d) = 0 then raise exception 'notify_order_change : ligne « avance conservée » introuvable'; end if;
    d := replace(d, old, new);
    execute d;
  end if;

  foreach fn in array array['public.market_order_action(uuid,text,text)', 'public.coop_order_action(uuid,text,text)'] loop
    d := pg_get_functiondef(fn::regprocedure);
    if position('deposit_status = case when' in d) = 0 then
      old := $a$set status = 'paye', payment_status = 'paye', payment_reference = note,$a$;
      new := $a$set status = 'paye', payment_status = 'paye', deposit_status = case when deposit_amount is null then deposit_status else 'soldee' end, payment_reference = note,$a$;
      if position(old in d) = 0 then raise exception '% : ligne « marquer_paye » introuvable', fn; end if;
      execute replace(d, old, new);
    end if;
  end loop;
end
$migration$;
