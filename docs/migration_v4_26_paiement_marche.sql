-- V4-26 (lot 93) — Paiement en ligne du marché entre producteurs. Additif : seulement de NOUVEAUX objets. APPLIQUÉE le 21/12/2026.
-- Prix, commission et stock sont calculés par le serveur ; le stock est réservé 24 h pour une commande non payée.
create table if not exists public.market_orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  listing_id uuid references public.market_listings(id) on delete set null,
  product_name text not null check (char_length(product_name) between 1 and 200),
  sale_unit text not null,
  unit_weight_kg numeric not null check (unit_weight_kg > 0),
  unit_price bigint not null check (unit_price > 0),
  qty integer not null check (qty > 0 and qty <= 100000),
  status text not null default 'cree' check (status in ('cree','paye','expediee','livree','recue','litige','annulee','remboursee')),
  payment_status text not null default 'a_payer' check (payment_status in ('a_payer','paye','rembourse')),
  currency text not null default 'FCFA' check (currency = 'FCFA'),
  gross_amount bigint not null check (gross_amount > 0),
  commission_rate numeric not null check (commission_rate >= 0 and commission_rate <= 50),
  commission_amount bigint not null check (commission_amount >= 0 and commission_amount <= gross_amount),
  seller_net bigint not null check (seller_net >= 0),
  commission_rule_id uuid references public.commission_rules(id),
  delivery_address text not null check (char_length(delivery_address) between 5 and 300),
  delivery_phone text not null check (char_length(delivery_phone) between 6 and 30),
  buyer_note text check (buyer_note is null or char_length(buyer_note) <= 500),
  payment_reference text,
  paid_at timestamptz, shipped_at timestamptz, delivered_at timestamptz, received_at timestamptz,
  payout_status text not null default 'non_du' check (payout_status in ('non_du','a_verser','verse','retenu')),
  payout_reference text, payout_at timestamptz,
  dispute_note text check (dispute_note is null or char_length(dispute_note) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (seller_net = gross_amount - commission_amount),
  check (gross_amount = unit_price * qty),
  check (buyer_id <> seller_id)
);
create index if not exists market_orders_buyer_idx on public.market_orders(buyer_id);
create index if not exists market_orders_seller_idx on public.market_orders(seller_id);
create index if not exists market_orders_listing_idx on public.market_orders(listing_id);
alter table public.market_orders enable row level security;
revoke all on public.market_orders from anon, authenticated;
grant select on public.market_orders to authenticated;
drop policy if exists market_orders_select on public.market_orders;
create policy market_orders_select on public.market_orders for select to authenticated
  using (buyer_id = auth.uid() or seller_id = auth.uid() or public.is_admin());
drop trigger if exists audit_market_orders on public.market_orders;
create trigger audit_market_orders after update on public.market_orders
  for each row execute function public.audit_row_change('status','payment_status','gross_amount','commission_amount','payout_status','payment_reference','payout_reference');

create table if not exists public.market_payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.market_orders(id),
  user_id uuid not null references public.profiles(id),
  provider text not null default 'notchpay' check (provider = 'notchpay'),
  amount bigint not null check (amount > 0),
  currency text not null default 'XAF',
  provider_reference text,
  status text not null default 'pending' check (status in ('pending','successful','failed','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists market_payments_order_idx on public.market_payments(order_id);
create unique index if not exists market_payments_ref_uidx on public.market_payments(provider_reference) where provider_reference is not null;
alter table public.market_payments enable row level security;
revoke all on public.market_payments from anon, authenticated;
grant select on public.market_payments to authenticated;
drop policy if exists market_payments_select on public.market_payments;
create policy market_payments_select on public.market_payments for select to authenticated using (user_id = auth.uid() or public.is_admin());

create or replace function public._market_units_left(p_listing uuid) returns integer language plpgsql stable security definer set search_path = public as $$
declare l public.market_listings; w numeric; total numeric; reserved numeric;
begin
  select * into l from public.market_listings where id = p_listing;
  if l.id is null then return 0; end if;
  w := case when coalesce(l.sale_unit,'kg') = 'kg' then 1 when l.sale_unit = 'tonne' then 1000 else l.unit_weight_kg end;
  if w is null or w <= 0 then return 0; end if;
  total := case when l.units_available is not null then l.units_available else l.volume_kg / w end;
  select coalesce(sum(qty), 0) into reserved from public.market_orders
   where listing_id = p_listing and status not in ('annulee','remboursee')
     and (status <> 'cree' or created_at > now() - interval '24 hours');
  return greatest(0, floor(total - reserved))::integer;
end $$;
revoke execute on function public._market_units_left(uuid) from public, anon, authenticated;

create or replace function public.market_units_left(p_listing uuid) returns integer language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null then 0 else public._market_units_left(p_listing) end
$$;
revoke execute on function public.market_units_left(uuid) from public, anon;
grant execute on function public.market_units_left(uuid) to authenticated;

create or replace function public.market_place_order(p_listing uuid, p_qty integer, p_address text, p_phone text, p_note text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); rl text; l public.market_listings; w numeric; up bigint; gross bigint; rr record; ca bigint; left_units integer; oid uuid := gen_random_uuid(); nm text;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select role into rl from public.profiles where id = uid;
  if rl is null or rl = 'ouvrier' then raise exception 'Ce type de compte ne peut pas commander'; end if;
  if p_qty is null or p_qty < 1 or p_qty > 100000 then raise exception 'Quantité invalide'; end if;
  if char_length(coalesce(btrim(p_address),'')) < 5 or char_length(coalesce(btrim(p_phone),'')) < 6 then raise exception 'Adresse et téléphone de livraison obligatoires'; end if;
  select * into l from public.market_listings where id = p_listing for update;
  if l.id is null or not l.active or l.moderation_status <> 'publiee' or l.status <> 'disponible_maintenant' then raise exception 'Offre indisponible'; end if;
  if l.seller_id = uid then raise exception 'Vous ne pouvez pas commander votre propre offre'; end if;
  if coalesce(l.currency, 'FCFA') not in ('FCFA','XAF') then raise exception 'Devise non gérée pour le paiement en ligne'; end if;
  w := case when coalesce(l.sale_unit,'kg') = 'kg' then 1 when l.sale_unit = 'tonne' then 1000 else l.unit_weight_kg end;
  if w is null or w <= 0 then raise exception 'Cette offre n''a pas de poids unitaire : paiement en ligne impossible'; end if;
  up := round(l.price_per_kg * w);
  if up is null or up <= 0 then raise exception 'Prix invalide'; end if;
  left_units := public._market_units_left(l.id);
  if p_qty > left_units then raise exception 'Quantité insuffisante : % disponible(s)', left_units; end if;
  gross := up * p_qty;
  select * into rr from public.compute_commission_rate('vente_producteur', null, l.seller_id, gross, current_date);
  ca := round(gross * rr.rate / 100.0);
  select coalesce(l.product_name, c.name, t.name, 'Produit du marché') into nm
    from (select 1) x left join public.crops c on c.id = l.crop_id left join public.livestock_types t on t.id = l.livestock_type_id;
  insert into public.market_orders(id, buyer_id, seller_id, listing_id, product_name, sale_unit, unit_weight_kg, unit_price, qty,
      gross_amount, commission_rate, commission_amount, seller_net, commission_rule_id, delivery_address, delivery_phone, buyer_note)
  values (oid, uid, l.seller_id, l.id, left(nm, 200), coalesce(l.sale_unit,'kg'), w, up, p_qty,
      gross, rr.rate, ca, gross - ca, rr.rule_id, btrim(p_address), btrim(p_phone), nullif(btrim(coalesce(p_note,'')),''));
  return oid;
end $$;
revoke execute on function public.market_place_order(uuid, integer, text, text, text) from public, anon;
grant execute on function public.market_place_order(uuid, integer, text, text, text) to authenticated;

create or replace function public.market_order_action(p_order uuid, p_action text, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); o public.market_orders; adm boolean := public.is_admin(); sadm boolean := public.is_super_admin(); note text := nullif(btrim(coalesce(p_note,'')),'');
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select * into o from public.market_orders where id = p_order for update;
  if o.id is null or not (o.buyer_id = uid or o.seller_id = uid or adm) then raise exception 'Commande introuvable'; end if;
  if note is not null and char_length(note) > 500 then raise exception 'Note trop longue'; end if;
  if p_action = 'annuler' then
    if not (o.buyer_id = uid or adm) or o.status <> 'cree' then raise exception 'Annulation impossible'; end if;
    update public.market_orders set status = 'annulee', updated_at = now() where id = o.id;
  elsif p_action = 'marquer_paye' then
    if not sadm or o.status <> 'cree' then raise exception 'Réservé au super administrateur, commande non payée uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du paiement obligatoire'; end if;
    update public.market_orders set status = 'paye', payment_status = 'paye', payment_reference = note, paid_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'expedier' then
    if not (o.seller_id = uid or adm) or o.status <> 'paye' then raise exception 'Expédition impossible : commande non payée'; end if;
    update public.market_orders set status = 'expediee', shipped_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'livree' then
    if not (o.seller_id = uid or adm) or o.status <> 'expediee' then raise exception 'Action impossible'; end if;
    update public.market_orders set status = 'livree', delivered_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'recevoir' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Réception impossible'; end if;
    update public.market_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'litige' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Litige impossible'; end if;
    if note is null or char_length(note) < 10 then raise exception 'Décrivez le problème (10 caractères minimum)'; end if;
    update public.market_orders set status = 'litige', dispute_note = note, payout_status = 'retenu', updated_at = now() where id = o.id;
  elsif p_action = 'liberer' then
    if not adm or o.status <> 'litige' then raise exception 'Réservé à l''administrateur, commande en litige'; end if;
    update public.market_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'rembourser' then
    if not sadm or o.payment_status <> 'paye' or o.payout_status = 'verse' then raise exception 'Remboursement impossible (non payée, ou reversement déjà fait)'; end if;
    update public.market_orders set status = 'remboursee', payment_status = 'rembourse', payout_status = 'non_du', updated_at = now() where id = o.id;
  elsif p_action = 'marquer_verse' then
    if not sadm or o.payout_status <> 'a_verser' then raise exception 'Réservé au super administrateur, reversement à faire uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du reversement obligatoire'; end if;
    update public.market_orders set payout_status = 'verse', payout_reference = note, payout_at = now(), updated_at = now() where id = o.id;
  else
    raise exception 'Action inconnue';
  end if;
end $$;
revoke execute on function public.market_order_action(uuid, text, text) from public, anon;
grant execute on function public.market_order_action(uuid, text, text) to authenticated;

create or replace function public.market_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text language plpgsql security definer set search_path = public as $$
declare o public.market_orders;
begin
  select * into o from public.market_orders where id = p_order for update;
  if o.id is null then return 'introuvable'; end if;
  if o.payment_status = 'paye' then return 'deja_paye'; end if;
  if o.status <> 'cree' then return 'etat_incompatible'; end if;
  if o.gross_amount <> p_amount then return 'montant_different'; end if;
  if p_ref is null or char_length(btrim(p_ref)) < 4 then return 'reference_invalide'; end if;
  update public.market_orders set status = 'paye', payment_status = 'paye', payment_reference = left(btrim(p_ref), 120), paid_at = now(), updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details) values (null, 'market_paid_online', 'market_orders', o.id, jsonb_build_object('reference', p_ref, 'amount', p_amount));
  return 'ok';
end $$;
revoke execute on function public.market_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.market_mark_paid_system(uuid, text, bigint) to service_role;

-- Faits financiers vers le CFE : mêmes types d'événements que la boutique, avec 'origine':'marche' (aucune migration CFE nécessaire).
create or replace function public.cfe_fait_marche() returns trigger language plpgsql security definer set search_path = public as $$
declare pl jsonb;
begin
  pl := jsonb_build_object('reference_interne', new.id::text, 'partenaire_ref', new.seller_id::text, 'acheteur_ref', new.buyer_id::text,
    'montant_fcfa', new.gross_amount::text, 'commission_fcfa', new.commission_amount::text, 'net_partenaire_fcfa', new.seller_net::text, 'devise', 'XAF', 'origine', 'marche');
  if new.payment_status = 'paye' and old.payment_status is distinct from 'paye' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_paid', pl, 'agrivia:market:' || new.id::text || ':paid') on conflict (idempotency_key) do nothing;
  end if;
  if new.payment_status = 'rembourse' and old.payment_status is distinct from 'rembourse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_refunded', pl, 'agrivia:market:' || new.id::text || ':refunded') on conflict (idempotency_key) do nothing;
  end if;
  if new.payout_status = 'verse' and old.payout_status is distinct from 'verse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_payout_made', pl || jsonb_build_object('reference_reversement', new.payout_reference), 'agrivia:market:' || new.id::text || ':payout') on conflict (idempotency_key) do nothing;
  end if;
  return null;
end $$;
revoke execute on function public.cfe_fait_marche() from public, anon, authenticated;
drop trigger if exists z_cfe_fait_marche on public.market_orders;
create trigger z_cfe_fait_marche after update on public.market_orders for each row execute function public.cfe_fait_marche();
