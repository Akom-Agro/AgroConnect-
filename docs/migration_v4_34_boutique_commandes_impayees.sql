-- V4-34 (lot 107) : une commande Boutique non payée ne garde plus le stock sans limite.
-- Annulée et stock remis après 24 h ; si un paiement est lancé mais pas encore confirmé, après 72 h.
-- Un paiement qui arrive après l'annulation n'est jamais perdu : la commande est reprise si le produit est encore
-- disponible, sinon le super administrateur est prévenu qu'il faut rembourser.
-- Idempotent, aucune suppression. Demande l'extension pg_cron (déjà utilisée pour le CFE).

alter table public.shop_orders add column if not exists expired_at timestamptz;

create or replace function public.shop_release_expired() returns integer
language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  for o in
    select s.id from public.shop_orders s
    where s.status = 'cree' and s.payment_status = 'a_payer'
      and (s.created_at < now() - interval '72 hours'
           or (s.created_at < now() - interval '24 hours'
               and not exists (select 1 from public.shop_payments p where p.order_id = s.id and p.status = 'pending' and p.provider_reference is not null)))
    for update of s skip locked
  loop
    update public.shop_orders set status = 'annulee', expired_at = now(), updated_at = now() where id = o.id;
    update public.shop_products sp set stock_qty = sp.stock_qty + i.qty
      from (select product_id, sum(qty)::int qty from public.shop_order_items where order_id = o.id group by product_id) i
      where sp.id = i.product_id;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function public.shop_release_expired() from public, anon, authenticated;

create or replace function public.shop_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text
language plpgsql security definer set search_path = public as $$
declare o public.shop_orders; missing boolean := false;
begin
  select * into o from public.shop_orders where id = p_order for update;
  if o.id is null then return 'introuvable'; end if;
  if o.payment_status = 'paye' then return 'deja_paye'; end if;
  if o.status not in ('cree', 'annulee') then return 'etat_incompatible'; end if;
  if o.gross_amount <> p_amount then return 'montant_different'; end if;
  if p_ref is null or char_length(btrim(p_ref)) < 4 then return 'reference_invalide'; end if;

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
      -- Argent reçu sur une commande qu'on ne peut plus honorer : une seule alerte par référence.
      if not exists (select 1 from public.audit_logs where action = 'shop_late_payment' and record_id = o.id and details->>'reference' = p_ref) then
        insert into public.audit_logs(user_id, action, table_name, record_id, details)
        values (null, 'shop_late_payment', 'shop_orders', o.id, jsonb_build_object('reference', p_ref, 'amount', p_amount));
        insert into public.notifications(user_id, title, body, type)
        select p.id, 'Paiement reçu sur une commande annulée : à rembourser',
               'Commande boutique n° ' || left(o.id::text, 8) || '. Référence ' || left(p_ref, 80) || '.', 'warning'
        from public.profiles p where p.role = 'super_admin';
      end if;
      return case when o.expired_at is null then 'etat_incompatible' else 'expiree_a_rembourser' end;
    end if;
    update public.shop_products sp set stock_qty = sp.stock_qty - i.qty
      from (select product_id, sum(qty)::int qty from public.shop_order_items where order_id = o.id group by product_id) i
      where sp.id = i.product_id;
  end if;

  update public.shop_orders set status = 'paye', payment_status = 'paye', payment_reference = left(btrim(p_ref), 120),
    paid_at = now(), expired_at = null, updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, 'shop_paid_online', 'shop_orders', o.id, jsonb_build_object('reference', p_ref, 'amount', p_amount));
  return 'ok';
end $$;
revoke execute on function public.shop_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.shop_mark_paid_system(uuid, text, bigint) to service_role;

-- Toutes les heures, côté base de données.
select cron.schedule('shop-release-expired', '7 * * * *', 'select public.shop_release_expired()');
