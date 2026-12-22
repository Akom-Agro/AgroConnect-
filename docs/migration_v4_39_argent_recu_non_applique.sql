-- Lot 113 / V4-39 (22/12/2026) : tout paiement reçu mais non applicable est signalé au super administrateur.
-- Cas couverts : double paiement d'une commande, paiement sur une commande annulée ou remboursée,
-- montant qui ne correspond plus, paiement tardif alors que le stock a été revendu. Idempotent.

create or replace function public._alert_unapplied_payment(p_table text, p_order uuid, p_ref text, p_amount bigint, p_reason text)
returns void language plpgsql security definer set search_path = public as $f$
declare lib text;
begin
  if exists (select 1 from public.audit_logs where action = 'payment_unapplied' and record_id = p_order and details->>'reference' = p_ref) then return; end if;
  lib := case p_table when 'shop_orders' then 'boutique' when 'market_orders' then 'marché' when 'payment_intents' then 'abonnement PRO' else 'vente groupée' end;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, 'payment_unapplied', p_table, p_order, jsonb_build_object('reference', p_ref, 'amount', p_amount, 'reason', p_reason));
  insert into public.notifications(user_id, title, body, type)
  select p.id, 'Argent reçu non appliqué : à vérifier et rembourser',
         'Commande ' || lib || ' n° ' || left(p_order::text, 8) || ' : ' || p_amount || ' FCFA, référence ' || left(coalesce(p_ref, '-'), 80) || '.', 'warning'
  from public.profiles p where p.role = 'super_admin';
end $f$;
revoke execute on function public._alert_unapplied_payment(text, uuid, text, bigint, text) from public, anon, authenticated;

create or replace function public._order_mark_paid(p_table text, p_order uuid, p_ref text, p_amount bigint)
returns text language plpgsql security definer set search_path = public as $f$
declare o jsonb; ref text := left(btrim(coalesce(p_ref, '')), 120); st text; dep bigint; gross bigint; kind text; res text; enough boolean;
begin
  if p_table not in ('market_orders','coop_orders') then return 'introuvable'; end if;
  execute format('select to_jsonb(t) from public.%I t where id = $1 for update', p_table) into o using p_order;
  if o is null then return 'introuvable'; end if;
  if char_length(ref) < 4 then return case when o->>'payment_status' = 'paye' then 'deja_paye' else 'reference_invalide' end; end if;
  -- la même référence ne compte jamais deux fois
  if ref = o->>'deposit_reference' or ref = o->>'payment_reference' then return 'deja_paye'; end if;
  st := o->>'status'; dep := (o->>'deposit_amount')::bigint; gross := (o->>'gross_amount')::bigint;

  if o->>'payment_status' = 'paye' then res := 'doublon_a_rembourser';
  elsif st not in ('cree','avance_payee') then res := 'etat_incompatible';
  elsif not coalesce((st = 'cree' and (p_amount = gross or p_amount = coalesce(dep, gross))) or (st = 'avance_payee' and p_amount = gross - dep), false) then res := 'montant_different';
  elsif st = 'cree' and (o->>'created_at')::timestamptz <= now() - interval '24 hours' then
    -- paiement tardif : le stock n'est plus réservé, on vérifie qu'il est toujours disponible
    if p_table = 'market_orders' then
      perform 1 from public.market_listings where id = (o->>'listing_id')::uuid for update;
      enough := public._market_units_left((o->>'listing_id')::uuid) >= (o->>'qty')::numeric;
    else
      perform 1 from public.cooperative_offers where id = (o->>'offer_id')::uuid and status = 'validé' for update;
      enough := found and public._coop_kg_left((o->>'offer_id')::uuid) >= (o->>'qty_kg')::numeric;
    end if;
    if not coalesce(enough, false) then res := 'stock_indisponible'; end if;
  end if;
  if res is not null then
    perform public._alert_unapplied_payment(p_table, p_order, ref, p_amount, res);
    return res;
  end if;

  if st = 'cree' and dep is not null and p_amount = dep then
    kind := 'avance';
    execute format('update public.%I set status = ''avance_payee'', payment_status = ''avance'', deposit_status = ''versee'', deposit_reference = $2, deposit_paid_at = now(), updated_at = now() where id = $1', p_table) using p_order, ref;
  else
    kind := case when st = 'cree' then 'total' else 'solde' end;
    execute format('update public.%I set status = ''paye'', payment_status = ''paye'', deposit_status = case when deposit_amount is null then ''aucune'' else ''soldee'' end, payment_reference = $2, paid_at = now(), updated_at = now() where id = $1', p_table) using p_order, ref;
  end if;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, case when p_table = 'market_orders' then 'market_paid_online' else 'coop_paid_online' end, p_table, p_order, jsonb_build_object('reference', ref, 'amount', p_amount, 'part', kind));
  return 'ok';
end $f$;
revoke execute on function public._order_mark_paid(text, uuid, text, bigint) from public, anon, authenticated;

create or replace function public.shop_mark_paid_system(p_order uuid, p_ref text, p_amount bigint)
returns text language plpgsql security definer set search_path = public as $f$
declare o public.shop_orders; missing boolean := false; ref text := left(btrim(coalesce(p_ref, '')), 120);
begin
  select * into o from public.shop_orders where id = p_order for update;
  if o.id is null then return 'introuvable'; end if;
  if char_length(ref) < 4 then return case when o.payment_status = 'paye' then 'deja_paye' else 'reference_invalide' end; end if;
  if ref = o.payment_reference then return 'deja_paye'; end if;
  if o.payment_status = 'paye' then
    perform public._alert_unapplied_payment('shop_orders', o.id, ref, p_amount, 'doublon_a_rembourser');
    return 'doublon_a_rembourser';
  end if;
  if o.status not in ('cree', 'annulee') then
    perform public._alert_unapplied_payment('shop_orders', o.id, ref, p_amount, 'etat_incompatible');
    return 'etat_incompatible';
  end if;
  if o.gross_amount <> p_amount then
    perform public._alert_unapplied_payment('shop_orders', o.id, ref, p_amount, 'montant_different');
    return 'montant_different';
  end if;
  if o.status = 'annulee' then
    if o.expired_at is not null then
      perform 1 from public.shop_products sp where sp.id in (select product_id from public.shop_order_items where order_id = o.id) for update;
      select exists (
        select 1 from (select product_id, sum(qty) qty from public.shop_order_items where order_id = o.id group by product_id) i
        left join public.shop_products sp on sp.id = i.product_id
        where sp.id is null or sp.status <> 'publie' or sp.stock_qty < i.qty
      ) into missing;
    end if;
    if o.expired_at is null or missing then
      perform public._alert_unapplied_payment('shop_orders', o.id, ref, p_amount, case when o.expired_at is null then 'commande_annulee' else 'stock_indisponible' end);
      return case when o.expired_at is null then 'etat_incompatible' else 'expiree_a_rembourser' end;
    end if;
    update public.shop_products sp set stock_qty = sp.stock_qty - i.qty
      from (select product_id, sum(qty)::int qty from public.shop_order_items where order_id = o.id group by product_id) i
      where sp.id = i.product_id;
  end if;
  update public.shop_orders set status = 'paye', payment_status = 'paye', payment_reference = ref,
    paid_at = now(), expired_at = null, updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, 'shop_paid_online', 'shop_orders', o.id, jsonb_build_object('reference', ref, 'amount', p_amount));
  return 'ok';
end $f$;
revoke execute on function public.shop_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.shop_mark_paid_system(uuid, text, bigint) to service_role;
