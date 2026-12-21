-- Lot 81 / V4-23 : commission VARIABLE + boutique des partenaires (publication validée, commandes, reversement) + faits vers le CFE.
-- Additive et idempotente. À essayer d'abord en transaction annulée (voir docs/RAPPORT_TESTS_V4_23.md), puis à appliquer.
-- Principes : le taux est TOUJOURS décidé par le serveur (règles de commission) et gardé sur chaque vente / ligne de commande ;
-- l'acheteur ne fournit jamais un prix ; tout changement de statut passe par une fonction ; le paiement en ligne réel reste fermé
-- (confirmation manuelle par le super administrateur, avec référence) tant que la passerelle réelle n'est pas ouverte.

-- ============================================================
-- 1. COMMISSION VARIABLE
-- ============================================================
create table if not exists public.commission_rules (
  id uuid primary key default gen_random_uuid(),
  label text not null check (char_length(label) between 3 and 120),
  scope text not null default 'tous' check (scope in ('tous','vente_producteur','boutique','groupee')),
  category text check (category is null or char_length(category) between 2 and 60),
  partner_id uuid references public.profiles(id) on delete cascade,          -- règle négociée avec UN vendeur / partenaire
  price_min numeric check (price_min is null or price_min >= 0),
  price_max numeric check (price_max is null or price_max >= 0),
  month_from int check (month_from is null or month_from between 1 and 12), -- saison : de ce mois ...
  month_to int check (month_to is null or month_to between 1 and 12),       -- ... à ce mois (peut chevaucher la fin d'année : 11 -> 2)
  valid_from date,
  valid_to date,
  rate_percent numeric not null check (rate_percent >= 0 and rate_percent <= 50),
  priority int not null default 0,
  active boolean not null default true,
  note text check (note is null or char_length(note) <= 500),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check ((month_from is null) = (month_to is null)),
  check (price_min is null or price_max is null or price_min <= price_max),
  check (valid_from is null or valid_to is null or valid_from <= valid_to)
);
alter table public.commission_rules enable row level security;
revoke all on public.commission_rules from anon, authenticated;
grant select, insert, update, delete on public.commission_rules to authenticated;
drop policy if exists commission_rules_select on public.commission_rules;
create policy commission_rules_select on public.commission_rules for select to authenticated
  using (public.is_admin() or partner_id = auth.uid());
drop policy if exists commission_rules_write on public.commission_rules;
create policy commission_rules_write on public.commission_rules for all to authenticated
  using (public.is_super_admin()) with check (public.is_super_admin());
drop trigger if exists audit_commission_rules on public.commission_rules;
create trigger audit_commission_rules after insert or update or delete on public.commission_rules
  for each row execute function public.audit_row_change('label','scope','category','partner_id','price_min','price_max','month_from','month_to','valid_from','valid_to','rate_percent','priority','active');

-- Choix du taux : règle négociée avec le partenaire d'abord, puis priorité, puis règle la plus précise, puis la plus récente.
-- Sans règle applicable : taux de base commission_config (7 % valeur de travail, à confirmer).
create or replace function public.compute_commission_rate(p_scope text, p_category text, p_partner uuid, p_amount numeric, p_date date default current_date)
returns table(rate numeric, rule_id uuid) language plpgsql stable security definer set search_path = public as $$
declare m int := extract(month from p_date)::int; r record; base numeric;
begin
  select cr.id as rid, cr.rate_percent as rp into r
  from public.commission_rules cr
  where cr.active and cr.scope in (p_scope, 'tous')
    and (cr.category is null or cr.category = p_category)
    and (cr.partner_id is null or cr.partner_id = p_partner)
    and (cr.price_min is null or p_amount >= cr.price_min)
    and (cr.price_max is null or p_amount <= cr.price_max)
    and (cr.valid_from is null or p_date >= cr.valid_from)
    and (cr.valid_to is null or p_date <= cr.valid_to)
    and (cr.month_from is null or case when cr.month_from <= cr.month_to then m between cr.month_from and cr.month_to
                                       else (m >= cr.month_from or m <= cr.month_to) end)
  order by (cr.partner_id is not null) desc, cr.priority desc,
    ((cr.category is not null)::int + ((cr.price_min is not null or cr.price_max is not null))::int
     + (cr.month_from is not null)::int + ((cr.valid_from is not null or cr.valid_to is not null))::int) desc,
    cr.created_at desc
  limit 1;
  if found then rate := r.rp; rule_id := r.rid; return next; return; end if;
  select cc.rate_percent into base from public.commission_config cc where cc.id = 1;
  rate := coalesce(base, 0); rule_id := null; return next;
end $$;
revoke execute on function public.compute_commission_rate(text, text, uuid, numeric, date) from public, anon;
grant execute on function public.compute_commission_rate(text, text, uuid, numeric, date) to authenticated;

alter table public.sales add column if not exists commission_rule_id uuid references public.commission_rules(id);
create or replace function public.set_sale_commission() returns trigger language plpgsql security definer set search_path = public as $$
declare cr record;
begin
  select * into cr from public.compute_commission_rate('vente_producteur', null, new.seller_id, new.gross_amount, current_date);
  new.commission_rate_applied := coalesce(cr.rate, 0);
  new.commission_rule_id := cr.rule_id;
  new.commission_amount := round(new.gross_amount * new.commission_rate_applied / 100.0, 2);
  new.net_amount := new.gross_amount - new.commission_amount;
  return new;
end $$;

-- ============================================================
-- 2. BOUTIQUE : PARTENAIRES
-- ============================================================
create table if not exists public.shop_partners (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  company_name text not null check (char_length(company_name) between 2 and 120),
  partner_type text not null check (partner_type in ('fournisseur_intrants','vendeur_engins','producteur_vendeur','cooperative','autre')),
  legal_ref text check (legal_ref is null or char_length(legal_ref) <= 80),   -- RCCM / NIU / n° d'agrément (texte libre, vérifié par l'administrateur)
  phone text not null check (char_length(phone) between 6 and 30),
  address text check (address is null or char_length(address) <= 300),
  payout_method text not null default 'mobile_money' check (payout_method in ('mobile_money','virement')),
  payout_account text not null check (char_length(payout_account) between 6 and 60),  -- numéro Mobile Money / compte : visible du partenaire et des administrateurs seulement
  status text not null default 'en_attente' check (status in ('en_attente','valide','suspendu','refuse')),
  review_note text check (review_note is null or char_length(review_note) <= 500),
  reviewed_by uuid,
  reviewed_at timestamptz,
  terms_version text not null,
  terms_accepted_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
alter table public.shop_partners enable row level security;
revoke all on public.shop_partners from anon, authenticated;
grant select, update on public.shop_partners to authenticated;   -- l'insertion passe par shop_apply_partner
drop policy if exists shop_partners_select on public.shop_partners;
create policy shop_partners_select on public.shop_partners for select to authenticated using (user_id = auth.uid() or public.is_admin());
drop policy if exists shop_partners_update on public.shop_partners;
create policy shop_partners_update on public.shop_partners for update to authenticated
  using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());

create or replace function public.shop_partners_guard() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_admin() then
    if new.status is distinct from old.status then
      if new.status in ('suspendu','refuse') and coalesce(btrim(new.review_note),'') = '' then raise exception 'Un motif est obligatoire pour suspendre ou refuser un partenaire'; end if;
      new.reviewed_by := auth.uid(); new.reviewed_at := now();
    end if;
    return new;
  end if;
  -- le partenaire ne change ni son statut, ni sa validation, ni son identité de compte
  if new.status is distinct from old.status or new.reviewed_by is distinct from old.reviewed_by or new.reviewed_at is distinct from old.reviewed_at
     or new.review_note is distinct from old.review_note or new.user_id <> old.user_id or new.terms_version is distinct from old.terms_version
     or new.terms_accepted_at is distinct from old.terms_accepted_at then
    raise exception 'Modification non autorisée';
  end if;
  return new;
end $$;
revoke execute on function public.shop_partners_guard() from public, anon, authenticated;
drop trigger if exists shop_partners_guard_trg on public.shop_partners;
create trigger shop_partners_guard_trg before update on public.shop_partners for each row execute function public.shop_partners_guard();
drop trigger if exists audit_shop_partners on public.shop_partners;
create trigger audit_shop_partners after insert or update on public.shop_partners
  for each row execute function public.audit_row_change('company_name','partner_type','status','payout_method','payout_account','legal_ref');

create or replace function public.shop_apply_partner(p_company text, p_type text, p_legal_ref text, p_phone text, p_address text, p_payout_method text, p_payout_account text, p_terms_version text, p_accept boolean)
returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); rl text;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select role into rl from public.profiles where id = uid;
  if rl is null or rl = 'ouvrier' then raise exception 'Ce type de compte ne peut pas devenir partenaire vendeur'; end if;
  if p_accept is not true then raise exception 'Vous devez accepter les conditions partenaires'; end if;
  if coalesce(btrim(p_terms_version),'') = '' then raise exception 'Version des conditions manquante'; end if;
  insert into public.shop_partners(user_id, company_name, partner_type, legal_ref, phone, address, payout_method, payout_account, terms_version)
  values (uid, btrim(p_company), p_type, nullif(btrim(coalesce(p_legal_ref,'')),''), btrim(p_phone), nullif(btrim(coalesce(p_address,'')),''), p_payout_method, btrim(p_payout_account), btrim(p_terms_version))
  on conflict (user_id) do update set company_name = excluded.company_name, partner_type = excluded.partner_type, legal_ref = excluded.legal_ref,
    phone = excluded.phone, address = excluded.address, payout_method = excluded.payout_method, payout_account = excluded.payout_account
  where public.shop_partners.status in ('en_attente','refuse');
end $$;
revoke execute on function public.shop_apply_partner(text,text,text,text,text,text,text,text,boolean) from public, anon;
grant execute on function public.shop_apply_partner(text,text,text,text,text,text,text,text,boolean) to authenticated;

-- ============================================================
-- 3. BOUTIQUE : PRODUITS (publication après validation de l'administrateur)
-- ============================================================
create table if not exists public.shop_products (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.shop_partners(user_id) on delete cascade,
  partner_name text,                                  -- recopié du partenaire (le nom est public, pas ses coordonnées)
  category text not null check (category in ('semences','engrais','phytosanitaire','veterinaire','aliment_betail','materiel','engin','produit_agricole','autre')),
  sector text not null default 'agriculture' check (sector in ('agriculture','elevage')),
  name text not null check (char_length(name) between 3 and 120),
  description text check (description is null or char_length(description) <= 2000),
  unit text not null check (char_length(unit) between 1 and 30),
  price bigint not null check (price > 0),            -- FCFA entiers (le CFE ne gère que des montants entiers en FCFA)
  stock_qty integer not null default 0 check (stock_qty >= 0),
  active_ingredient text check (active_ingredient is null or char_length(active_ingredient) <= 200),
  regulatory_ref text check (regulatory_ref is null or char_length(regulatory_ref) <= 120),   -- n° d'homologation (phytosanitaire) ou AMM (vétérinaire)
  photos text[] not null default '{}' check (cardinality(photos) <= 6),
  status text not null default 'brouillon' check (status in ('brouillon','soumis','publie','refuse','suspendu','archive')),
  review_note text check (review_note is null or char_length(review_note) <= 500),
  reviewed_by uuid,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists shop_products_partner_idx on public.shop_products(partner_id);
create index if not exists shop_products_status_idx on public.shop_products(status, category);
alter table public.shop_products enable row level security;
revoke all on public.shop_products from anon, authenticated;
grant select on public.shop_products to anon;
grant select, insert, update, delete on public.shop_products to authenticated;
drop policy if exists shop_products_public on public.shop_products;
create policy shop_products_public on public.shop_products for select to anon, authenticated
  using (status = 'publie' or partner_id = auth.uid() or public.is_admin());
drop policy if exists shop_products_insert on public.shop_products;
create policy shop_products_insert on public.shop_products for insert to authenticated
  with check (partner_id = auth.uid() and status in ('brouillon','soumis')
              and exists (select 1 from public.shop_partners sp where sp.user_id = auth.uid() and sp.status = 'valide'));
drop policy if exists shop_products_update on public.shop_products;
create policy shop_products_update on public.shop_products for update to authenticated
  using (partner_id = auth.uid() or public.is_admin()) with check (partner_id = auth.uid() or public.is_admin());
drop policy if exists shop_products_delete on public.shop_products;
create policy shop_products_delete on public.shop_products for delete to authenticated
  using ((partner_id = auth.uid() and status in ('brouillon','refuse','archive')) or public.is_admin());

create or replace function public.shop_products_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare pstat text; pname text; txt text; bad text;
begin
  select status, company_name into pstat, pname from public.shop_partners where user_id = new.partner_id;
  new.partner_name := pname;
  new.updated_at := now();
  -- produits interdits (matières actives marquées « interdit » par le comité) : refus à l'enregistrement
  txt := lower(coalesce(new.name,'') || ' ' || coalesce(new.active_ingredient,'') || ' ' || coalesce(new.description,''));
  select ai.name into bad from public.active_ingredients ai
   where ai.legal_status = 'interdit' and char_length(ai.name) >= 4 and position(lower(ai.name) in txt) > 0 limit 1;
  if bad is not null then raise exception 'Produit refusé : la matière active « % » est interdite', bad; end if;
  -- produit réglementé : référence obligatoire pour soumettre ou publier
  if new.category in ('phytosanitaire','veterinaire') and new.status in ('soumis','publie') and char_length(coalesce(btrim(new.regulatory_ref),'')) < 3 then
    raise exception 'Numéro d''homologation (phytosanitaire) ou d''AMM (vétérinaire) obligatoire';
  end if;
  if tg_op = 'INSERT' then
    if not public.is_admin() and (new.status not in ('brouillon','soumis') or pstat is distinct from 'valide') then raise exception 'Partenaire non validé ou statut non autorisé'; end if;
    return new;
  end if;
  if public.is_admin() then
    if new.status is distinct from old.status then
      if new.status in ('refuse','suspendu') and coalesce(btrim(new.review_note),'') = '' then raise exception 'Un motif est obligatoire pour refuser ou suspendre un produit'; end if;
      if new.status = 'publie' and pstat is distinct from 'valide' then raise exception 'Le partenaire doit être validé avant la publication'; end if;
      new.reviewed_by := auth.uid(); new.reviewed_at := now();
    end if;
    return new;
  end if;
  -- partenaire : jamais publie / refuse / suspendu lui-même
  if new.status is distinct from old.status and new.status not in ('brouillon','soumis','archive') then raise exception 'Seul l''administrateur publie ou refuse un produit'; end if;
  if old.status in ('refuse','suspendu') and new.status = 'publie' then raise exception 'Non autorisé'; end if;
  if new.partner_id <> old.partner_id or new.reviewed_by is distinct from old.reviewed_by or new.reviewed_at is distinct from old.reviewed_at
     or new.review_note is distinct from old.review_note then raise exception 'Modification non autorisée'; end if;
  -- une fiche publiée dont le contenu change repart en validation (le prix et le stock peuvent évoluer sans nouvelle validation)
  if old.status = 'publie' and new.status = 'publie' and (new.name is distinct from old.name or new.category is distinct from old.category
     or new.description is distinct from old.description or new.active_ingredient is distinct from old.active_ingredient
     or new.regulatory_ref is distinct from old.regulatory_ref or new.photos is distinct from old.photos or new.unit is distinct from old.unit) then
    new.status := 'soumis';
  end if;
  return new;
end $$;
revoke execute on function public.shop_products_guard() from public, anon, authenticated;
drop trigger if exists shop_products_guard_trg on public.shop_products;
create trigger shop_products_guard_trg before insert or update on public.shop_products for each row execute function public.shop_products_guard();
drop trigger if exists audit_shop_products on public.shop_products;
create trigger audit_shop_products after update or delete on public.shop_products
  for each row execute function public.audit_row_change('name','category','price','status','regulatory_ref');

-- ============================================================
-- 4. BOUTIQUE : COMMANDES
-- ============================================================
create table if not exists public.shop_orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles(id),
  partner_id uuid not null references public.shop_partners(user_id),
  status text not null default 'cree' check (status in ('cree','paye','expediee','livree','recue','litige','annulee','remboursee')),
  payment_status text not null default 'a_payer' check (payment_status in ('a_payer','paye','rembourse')),
  currency text not null default 'FCFA' check (currency = 'FCFA'),
  gross_amount bigint not null check (gross_amount > 0),
  commission_amount bigint not null check (commission_amount >= 0 and commission_amount <= gross_amount),
  partner_net bigint not null check (partner_net >= 0),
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
  check (partner_net = gross_amount - commission_amount),
  check (buyer_id <> partner_id)
);
create index if not exists shop_orders_buyer_idx on public.shop_orders(buyer_id);
create index if not exists shop_orders_partner_idx on public.shop_orders(partner_id);
create table if not exists public.shop_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.shop_orders(id) on delete cascade,
  product_id uuid references public.shop_products(id) on delete set null,
  product_name text not null, category text not null, unit text not null,
  unit_price bigint not null check (unit_price > 0),
  qty integer not null check (qty > 0 and qty <= 100000),
  line_total bigint not null check (line_total = unit_price * qty),
  commission_rate numeric not null check (commission_rate >= 0 and commission_rate <= 50),
  commission_amount bigint not null check (commission_amount >= 0 and commission_amount <= line_total),
  commission_rule_id uuid references public.commission_rules(id)
);
create index if not exists shop_order_items_order_idx on public.shop_order_items(order_id);
alter table public.shop_orders enable row level security;
alter table public.shop_order_items enable row level security;
revoke all on public.shop_orders, public.shop_order_items from anon, authenticated;
grant select on public.shop_orders, public.shop_order_items to authenticated;   -- aucune écriture directe : tout passe par les fonctions
drop policy if exists shop_orders_select on public.shop_orders;
create policy shop_orders_select on public.shop_orders for select to authenticated
  using (buyer_id = auth.uid() or partner_id = auth.uid() or public.is_admin());
drop policy if exists shop_order_items_select on public.shop_order_items;
create policy shop_order_items_select on public.shop_order_items for select to authenticated
  using (exists (select 1 from public.shop_orders o where o.id = order_id and (o.buyer_id = auth.uid() or o.partner_id = auth.uid() or public.is_admin())));
drop trigger if exists audit_shop_orders on public.shop_orders;
create trigger audit_shop_orders after update on public.shop_orders
  for each row execute function public.audit_row_change('status','payment_status','gross_amount','commission_amount','payout_status','payment_reference','payout_reference');

-- Passer commande : prix, stock, commission calculés ICI ; une commande = un seul partenaire.
create or replace function public.shop_place_order(p_partner uuid, p_items jsonb, p_address text, p_phone text, p_note text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); rl text; pstat text; it jsonb; pr public.shop_products; q int; lt bigint; rr record; ca bigint;
  oid uuid := gen_random_uuid(); tot bigint := 0; com bigint := 0; n int := 0;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select role into rl from public.profiles where id = uid;
  if rl is null or rl = 'ouvrier' then raise exception 'Ce type de compte ne peut pas commander'; end if;
  if uid = p_partner then raise exception 'Vous ne pouvez pas commander vos propres produits'; end if;
  select status into pstat from public.shop_partners where user_id = p_partner;
  if pstat is distinct from 'valide' then raise exception 'Partenaire indisponible'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) not between 1 and 30 then raise exception 'Panier invalide (1 à 30 lignes)'; end if;
  if char_length(coalesce(btrim(p_address),'')) < 5 or char_length(coalesce(btrim(p_phone),'')) < 6 then raise exception 'Adresse et téléphone de livraison obligatoires'; end if;
  insert into public.shop_orders(id, buyer_id, partner_id, gross_amount, commission_amount, partner_net, delivery_address, delivery_phone, buyer_note)
  values (oid, uid, p_partner, 1, 0, 1, btrim(p_address), btrim(p_phone), nullif(btrim(coalesce(p_note,'')),''));   -- totaux corrigés plus bas
  for it in select * from jsonb_array_elements(p_items) loop
    begin q := (it->>'qty')::int; exception when others then raise exception 'Quantité invalide'; end;
    if q is null or q < 1 or q > 100000 then raise exception 'Quantité invalide'; end if;
    select * into pr from public.shop_products where id = (it->>'product_id')::uuid for update;
    if pr.id is null or pr.status <> 'publie' or pr.partner_id <> p_partner then raise exception 'Produit indisponible'; end if;
    if pr.stock_qty < q then raise exception 'Stock insuffisant pour « % »', pr.name; end if;
    lt := pr.price * q;
    select * into rr from public.compute_commission_rate('boutique', pr.category, p_partner, lt, current_date);
    ca := round(lt * rr.rate / 100.0);
    insert into public.shop_order_items(order_id, product_id, product_name, category, unit, unit_price, qty, line_total, commission_rate, commission_amount, commission_rule_id)
    values (oid, pr.id, pr.name, pr.category, pr.unit, pr.price, q, lt, rr.rate, ca, rr.rule_id);
    update public.shop_products set stock_qty = stock_qty - q where id = pr.id;
    tot := tot + lt; com := com + ca; n := n + 1;
  end loop;
  update public.shop_orders set gross_amount = tot, commission_amount = com, partner_net = tot - com where id = oid;
  return oid;
end $$;
revoke execute on function public.shop_place_order(uuid, jsonb, text, text, text) from public, anon;
grant execute on function public.shop_place_order(uuid, jsonb, text, text, text) to authenticated;

-- Actions sur une commande : acheteur (annuler, recevoir, litige), partenaire (expédier, livrer), administrateur (payé, reverser, libérer, rembourser).
create or replace function public.shop_order_action(p_order uuid, p_action text, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); o public.shop_orders; adm boolean := public.is_admin(); sadm boolean := public.is_super_admin(); note text := nullif(btrim(coalesce(p_note,'')),'');
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select * into o from public.shop_orders where id = p_order for update;
  if o.id is null or not (o.buyer_id = uid or o.partner_id = uid or adm) then raise exception 'Commande introuvable'; end if;
  if note is not null and char_length(note) > 500 then raise exception 'Note trop longue'; end if;

  if p_action = 'annuler' then
    if not (o.buyer_id = uid or adm) or o.status <> 'cree' then raise exception 'Annulation impossible'; end if;
    update public.shop_orders set status = 'annulee', updated_at = now() where id = o.id;
    update public.shop_products sp set stock_qty = sp.stock_qty + i.qty from public.shop_order_items i where i.order_id = o.id and sp.id = i.product_id;
  elsif p_action = 'marquer_paye' then
    if not sadm or o.status <> 'cree' then raise exception 'Réservé au super administrateur, commande non payée uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du paiement obligatoire'; end if;
    update public.shop_orders set status = 'paye', payment_status = 'paye', payment_reference = note, paid_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'expedier' then
    if not (o.partner_id = uid or adm) or o.status <> 'paye' then raise exception 'Expédition impossible : commande non payée'; end if;
    update public.shop_orders set status = 'expediee', shipped_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'livree' then
    if not (o.partner_id = uid or adm) or o.status <> 'expediee' then raise exception 'Action impossible'; end if;
    update public.shop_orders set status = 'livree', delivered_at = now(), updated_at = now() where id = o.id;
  elsif p_action = 'recevoir' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Réception impossible'; end if;
    update public.shop_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'litige' then
    if not (o.buyer_id = uid or adm) or o.status not in ('expediee','livree') then raise exception 'Litige impossible'; end if;
    if note is null or char_length(note) < 10 then raise exception 'Décrivez le problème (10 caractères minimum)'; end if;
    update public.shop_orders set status = 'litige', dispute_note = note, payout_status = 'retenu', updated_at = now() where id = o.id;
  elsif p_action = 'liberer' then
    if not adm or o.status <> 'litige' then raise exception 'Réservé à l''administrateur, commande en litige'; end if;
    update public.shop_orders set status = 'recue', received_at = now(), payout_status = 'a_verser', updated_at = now() where id = o.id;
  elsif p_action = 'rembourser' then
    if not sadm or o.payment_status <> 'paye' or o.payout_status = 'verse' then raise exception 'Remboursement impossible (non payée, ou reversement déjà fait)'; end if;
    update public.shop_orders set status = 'remboursee', payment_status = 'rembourse', payout_status = 'non_du', updated_at = now() where id = o.id;
    update public.shop_products sp set stock_qty = sp.stock_qty + i.qty from public.shop_order_items i where i.order_id = o.id and sp.id = i.product_id;
  elsif p_action = 'marquer_verse' then
    if not sadm or o.payout_status <> 'a_verser' then raise exception 'Réservé au super administrateur, reversement à faire uniquement'; end if;
    if note is null or char_length(note) < 4 then raise exception 'Référence du reversement obligatoire'; end if;
    update public.shop_orders set payout_status = 'verse', payout_reference = note, payout_at = now(), updated_at = now() where id = o.id;
  else
    raise exception 'Action inconnue';
  end if;
end $$;
revoke execute on function public.shop_order_action(uuid, text, text) from public, anon;
grant execute on function public.shop_order_action(uuid, text, text) to authenticated;

-- ============================================================
-- 5. FAITS FINANCIERS VERS LE CFE (journal en ajout seulement ; envoi ÉTEINT tant que l'interrupteur est éteint)
-- ============================================================
alter table public.cfe_outbox drop constraint if exists cfe_outbox_event_type_check;
alter table public.cfe_outbox add constraint cfe_outbox_event_type_check check (event_type in
  ('pro_payment_confirmed','pro_payment_refunded','shop_order_paid','shop_order_refunded','shop_payout_made','sale_commission_due','sale_commission_paid','sale_commission_cancelled'));

create or replace function public.cfe_fait_boutique() returns trigger language plpgsql security definer set search_path = public as $$
declare pl jsonb;
begin
  pl := jsonb_build_object('reference_interne', new.id::text, 'partenaire_ref', new.partner_id::text, 'acheteur_ref', new.buyer_id::text,
    'montant_fcfa', new.gross_amount::text, 'commission_fcfa', new.commission_amount::text, 'net_partenaire_fcfa', new.partner_net::text, 'devise', 'XAF');
  if new.payment_status = 'paye' and old.payment_status is distinct from 'paye' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_paid', pl, 'agrivia:shop:' || new.id::text || ':paid') on conflict (idempotency_key) do nothing;
  end if;
  if new.payment_status = 'rembourse' and old.payment_status is distinct from 'rembourse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_refunded', pl, 'agrivia:shop:' || new.id::text || ':refunded') on conflict (idempotency_key) do nothing;
  end if;
  if new.payout_status = 'verse' and old.payout_status is distinct from 'verse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_payout_made', pl || jsonb_build_object('reference_reversement', new.payout_reference), 'agrivia:shop:' || new.id::text || ':payout') on conflict (idempotency_key) do nothing;
  end if;
  return null;
end $$;
revoke execute on function public.cfe_fait_boutique() from public, anon, authenticated;
drop trigger if exists z_cfe_fait_boutique on public.shop_orders;
create trigger z_cfe_fait_boutique after update on public.shop_orders for each row execute function public.cfe_fait_boutique();

-- Ventes entre producteurs et acheteurs, paiement direct (modèle B) : la COMMISSION due est un fait (créance), pas un encaissement.
create or replace function public.cfe_fait_vente() returns trigger language plpgsql security definer set search_path = public as $$
declare pl jsonb; ca bigint;
begin
  if upper(coalesce(new.currency,'')) not in ('FCFA','XAF') or new.payment_mode <> 'direct' then return null; end if;
  ca := round(new.commission_amount);
  pl := jsonb_build_object('reference_interne', new.id::text, 'vendeur_ref', new.seller_id::text, 'montant_brut_fcfa', round(new.gross_amount)::bigint::text,
    'taux', new.commission_rate_applied::text, 'commission_fcfa', ca::text, 'devise', 'XAF');
  if tg_op = 'INSERT' then
    if new.status = 'confirmee' and ca > 0 then
      insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('sale_commission_due', pl, 'agrivia:sale:' || new.id::text || ':due') on conflict (idempotency_key) do nothing;
    end if;
    return null;
  end if;
  if new.status = 'confirmee' and old.status is distinct from 'confirmee' and ca > 0 then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('sale_commission_due', pl, 'agrivia:sale:' || new.id::text || ':due') on conflict (idempotency_key) do nothing;
  end if;
  if new.commission_status = 'payee' and old.commission_status is distinct from 'payee' and ca > 0 then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('sale_commission_paid', pl, 'agrivia:sale:' || new.id::text || ':paid') on conflict (idempotency_key) do nothing;
  end if;
  if new.status = 'annulee' and old.status = 'confirmee' and ca > 0 then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('sale_commission_cancelled', pl, 'agrivia:sale:' || new.id::text || ':cancelled') on conflict (idempotency_key) do nothing;
  end if;
  return null;
end $$;
revoke execute on function public.cfe_fait_vente() from public, anon, authenticated;
drop trigger if exists z_cfe_fait_vente on public.sales;
create trigger z_cfe_fait_vente after insert or update on public.sales for each row execute function public.cfe_fait_vente();
