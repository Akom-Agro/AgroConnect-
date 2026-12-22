-- V4-31 (lot 101) — Garantie (avance) sur les commandes du marché et des ventes groupées. Additif.
-- Règles : avance 30 % (produit disponible) ou 50 % (avant récolte / grosse commande) ; solde payé en ligne avant expédition ;
-- tout est calculé par le SERVEUR. La boutique reste payée à 100 %.

create table if not exists public.deposit_config (
  id integer primary key default 1 check (id = 1),
  enabled boolean not null default true,
  rate_ready numeric not null default 30 check (rate_ready > 0 and rate_ready < 100),
  rate_preorder numeric not null default 50 check (rate_preorder > 0 and rate_preorder < 100),
  large_amount bigint not null default 100000 check (large_amount > 0),
  balance_hours integer not null default 48 check (balance_hours between 1 and 720),
  updated_at timestamptz not null default now()
);
insert into public.deposit_config(id) values (1) on conflict (id) do nothing;
alter table public.deposit_config enable row level security;
revoke all on public.deposit_config from anon, authenticated;
grant select on public.deposit_config to authenticated;
create policy deposit_config_select on public.deposit_config for select to authenticated using (true);

do $$
declare t text;
begin
  foreach t in array array['market_orders','coop_orders'] loop
    execute format('alter table public.%I
      add column if not exists deposit_rate numeric,
      add column if not exists deposit_amount bigint,
      add column if not exists deposit_status text not null default ''aucune'',
      add column if not exists deposit_reference text,
      add column if not exists deposit_paid_at timestamptz,
      add column if not exists preparation_at timestamptz,
      add column if not exists ready_at timestamptz,
      add column if not exists balance_due_at timestamptz,
      add column if not exists cancel_reason text,
      add column if not exists forfeit_commission bigint,
      add column if not exists forfeit_net bigint', t);
    execute format('alter table public.%I drop constraint if exists %I', t, t || '_status_check');
    execute format('alter table public.%I add constraint %I check (status in (''cree'',''avance_payee'',''paye'',''expediee'',''livree'',''recue'',''litige'',''annulee'',''remboursee''))', t, t || '_status_check');
    execute format('alter table public.%I drop constraint if exists %I', t, t || '_payment_status_check');
    execute format('alter table public.%I add constraint %I check (payment_status in (''a_payer'',''avance'',''paye'',''rembourse''))', t, t || '_payment_status_check');
    execute format('alter table public.%I add constraint %I check (deposit_status in (''aucune'',''a_payer'',''versee'',''soldee'',''rendue'',''conservee''))', t, t || '_deposit_status_check');
    execute format('alter table public.%I add constraint %I check (deposit_amount is null or (deposit_amount > 0 and deposit_amount < gross_amount))', t, t || '_deposit_amount_check');
  end loop;
end $$;

-- L'avance est fixée à la création de la commande (le navigateur ne la fournit jamais).
create or replace function public.set_order_deposit() returns trigger language plpgsql security definer set search_path = public as $$
declare c public.deposit_config; pre boolean := false; dep bigint; rate numeric;
begin
  new.deposit_rate := null; new.deposit_amount := null; new.deposit_status := 'aucune';
  select * into c from public.deposit_config where id = 1;
  if c.id is null or not c.enabled then return new; end if;
  if tg_table_name = 'market_orders' then
    select (l.status <> 'disponible_maintenant' or coalesce(l.available_from > current_date, false)) into pre from public.market_listings l where l.id = new.listing_id;
  else
    select coalesce(o.harvest_date > current_date, false) into pre from public.cooperative_offers o where o.id = new.offer_id;
  end if;
  rate := case when coalesce(pre, false) or new.gross_amount >= c.large_amount then c.rate_preorder else c.rate_ready end;
  dep := ceil(new.gross_amount * rate / 100.0);
  if dep >= 1 and dep < new.gross_amount then
    new.deposit_rate := rate; new.deposit_amount := dep; new.deposit_status := 'a_payer';
  end if;
  return new;
end $$;
revoke all on function public.set_order_deposit() from public, anon, authenticated;
create or replace trigger a_set_deposit before insert on public.market_orders for each row execute function public.set_order_deposit();
create or replace trigger a_set_deposit before insert on public.coop_orders for each row execute function public.set_order_deposit();

-- Les kilos d'une commande avec avance restent réservés.
create or replace function public._coop_kg_left(p_offer uuid) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce((select sum(volume_kg) from public.commitments where offer_id = p_offer and status = 'actif'), 0)
       - coalesce((select sum(qty_kg) from public.coop_orders where offer_id = p_offer
                   and (status in ('avance_payee','paye','expediee','livree','recue','litige') or (status = 'cree' and created_at > now() - interval '24 hours'))), 0);
$$;

-- Confirmation d'un paiement (avance, solde ou total). Une même référence ne compte JAMAIS deux fois.
create or replace function public._order_mark_paid(p_table text, p_order uuid, p_ref text, p_amount bigint) returns text
language plpgsql security definer set search_path = public as $$
declare o jsonb; ref text := left(btrim(coalesce(p_ref, '')), 120); st text; dep bigint; gross bigint; kind text;
begin
  if p_table not in ('market_orders','coop_orders') then return 'introuvable'; end if;
  execute format('select to_jsonb(t) from public.%I t where id = $1 for update', p_table) into o using p_order;
  if o is null then return 'introuvable'; end if;
  if o->>'payment_status' = 'paye' then return 'deja_paye'; end if;
  if char_length(ref) < 4 then return 'reference_invalide'; end if;
  if ref = o->>'deposit_reference' then return 'deja_paye'; end if;
  st := o->>'status'; dep := (o->>'deposit_amount')::bigint; gross := (o->>'gross_amount')::bigint;
  if st = 'cree' and dep is not null and p_amount = dep then
    kind := 'avance';
    execute format('update public.%I set status = ''avance_payee'', payment_status = ''avance'', deposit_status = ''versee'', deposit_reference = $2, deposit_paid_at = now(), updated_at = now() where id = $1', p_table) using p_order, ref;
  elsif (st = 'cree' and p_amount = gross) or (st = 'avance_payee' and p_amount = gross - dep) then
    kind := case when st = 'cree' then 'total' else 'solde' end;
    execute format('update public.%I set status = ''paye'', payment_status = ''paye'', deposit_status = case when deposit_amount is null then ''aucune'' else ''soldee'' end, payment_reference = $2, paid_at = now(), updated_at = now() where id = $1', p_table) using p_order, ref;
  elsif st not in ('cree','avance_payee') then
    return 'etat_incompatible';
  else
    return 'montant_different';
  end if;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, case when p_table = 'market_orders' then 'market_paid_online' else 'coop_paid_online' end, p_table, p_order, jsonb_build_object('reference', ref, 'amount', p_amount, 'part', kind));
  return 'ok';
end $$;
revoke all on function public._order_mark_paid(text, uuid, text, bigint) from public, anon, authenticated;

create or replace function public.market_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text
language sql security definer set search_path = public as $$ select public._order_mark_paid('market_orders', p_order, p_ref, p_amount) $$;
create or replace function public.coop_mark_paid_system(p_order uuid, p_ref text, p_amount bigint) returns text
language sql security definer set search_path = public as $$ select public._order_mark_paid('coop_orders', p_order, p_ref, p_amount) $$;
revoke all on function public.market_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
revoke all on function public.coop_mark_paid_system(uuid, text, bigint) from public, anon, authenticated;
grant execute on function public.market_mark_paid_system(uuid, text, bigint) to service_role;
grant execute on function public.coop_mark_paid_system(uuid, text, bigint) to service_role;

-- Préparation, solde et annulation d'une commande avec avance.
create or replace function public.deposit_order_action(p_kind text, p_order uuid, p_action text, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); tbl text; pt text; o jsonb; adm boolean := coalesce(public.is_admin(), false); sadm boolean := coalesce(public.is_super_admin(), false);
  buyer boolean; seller boolean; st text; dep bigint; pending boolean; com bigint; net bigint; hrs int; note text := nullif(btrim(coalesce(p_note,'')),'');
  r record; n int; i int := 0; tg bigint; acc_g bigint := 0; acc_c bigint := 0; sg bigint; sc bigint;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  if p_kind = 'market' then tbl := 'market_orders'; pt := 'market_payments';
  elsif p_kind = 'coop' then tbl := 'coop_orders'; pt := 'coop_payments';
  else raise exception 'Action inconnue'; end if;
  execute format('select to_jsonb(t) from public.%I t where id = $1 for update', tbl) into o using p_order;
  buyer := coalesce((o->>'buyer_id')::uuid = uid, false); seller := coalesce((o->>'seller_id')::uuid = uid, false);
  if o is null or not (buyer or seller or adm) then raise exception 'Commande introuvable'; end if;
  st := o->>'status'; dep := (o->>'deposit_amount')::bigint;
  if dep is null then raise exception 'Cette commande n''a pas d''avance'; end if;
  execute format('select exists (select 1 from public.%I where order_id = $1 and status = ''pending'' and provider_reference is not null and provider_reference is distinct from $2 and created_at > now() - interval ''30 minutes'')', pt)
    into pending using p_order, o->>'deposit_reference';

  if p_action in ('annuler_avec_avance','abandonner','solde_non_paye','annuler_vendeur','recolte_perdue') and pending then
    raise exception 'Un paiement du solde est en cours : vérifiez-le d''abord (ou attendez 30 minutes)';
  end if;

  if p_action = 'preparer' then
    if not (seller or adm) or st <> 'avance_payee' or o->>'preparation_at' is not null then raise exception 'Action impossible'; end if;
    execute format('update public.%I set preparation_at = now(), updated_at = now() where id = $1', tbl) using p_order;
  elsif p_action = 'prete' then
    if not (seller or adm) or st <> 'avance_payee' or o->>'ready_at' is not null then raise exception 'Action impossible'; end if;
    select balance_hours into hrs from public.deposit_config where id = 1;
    execute format('update public.%I set preparation_at = coalesce(preparation_at, now()), ready_at = now(), balance_due_at = now() + make_interval(hours => $2), updated_at = now() where id = $1', tbl) using p_order, coalesce(hrs, 48);
  elsif p_action = 'annuler_avec_avance' then
    if not (buyer or adm) or st <> 'avance_payee' then raise exception 'Annulation impossible'; end if;
    if o->>'preparation_at' is not null then raise exception 'La préparation a commencé : l''avance ne peut plus être rendue'; end if;
    execute format('update public.%I set status = ''remboursee'', payment_status = ''rembourse'', deposit_status = ''rendue'', cancel_reason = ''acheteur'', payout_status = ''non_du'', updated_at = now() where id = $1', tbl) using p_order;
  elsif p_action in ('annuler_vendeur','recolte_perdue') then
    if not (seller or adm) or st not in ('avance_payee','paye') then raise exception 'Annulation impossible'; end if;
    if note is not null and char_length(note) > 500 then raise exception 'Note trop longue'; end if;
    execute format('update public.%I set status = ''remboursee'', payment_status = ''rembourse'', deposit_status = ''rendue'', cancel_reason = $2, payout_status = ''non_du'', updated_at = now() where id = $1', tbl)
      using p_order, case when p_action = 'recolte_perdue' then 'recolte_perdue' else 'vendeur_indisponible' end;
  elsif p_action in ('abandonner','solde_non_paye') then
    if st <> 'avance_payee' then raise exception 'Action impossible'; end if;
    if p_action = 'abandonner' then
      if not (buyer or adm) or o->>'preparation_at' is null then raise exception 'Action impossible'; end if;
    else
      if not (seller or adm) or o->>'ready_at' is null then raise exception 'La commande doit d''abord être marquée prête'; end if;
      if now() <= (o->>'balance_due_at')::timestamptz then raise exception 'Le délai de paiement du solde n''est pas terminé'; end if;
    end if;
    com := round(dep * (o->>'commission_rate')::numeric / 100.0); net := dep - com;
    execute format('update public.%I set status = ''annulee'', deposit_status = ''conservee'', cancel_reason = $2, forfeit_commission = $3, forfeit_net = $4, payout_status = case when $4 > 0 then ''a_verser'' else ''non_du'' end, updated_at = now() where id = $1', tbl)
      using p_order, case when p_action = 'abandonner' then 'acheteur_apres_preparation' else 'solde_non_paye' end, com, net;
    if p_kind = 'coop' then
      -- L'avance conservée est partagée entre les producteurs dans les mêmes proportions que la commande.
      select count(*), coalesce(sum(gross_share), 0) into n, tg from public.coop_order_shares where order_id = p_order;
      for r in select id, gross_share from public.coop_order_shares where order_id = p_order order by id loop
        i := i + 1;
        if i = n then sg := dep - acc_g; sc := com - acc_c;
        else sg := round(dep * r.gross_share::numeric / nullif(tg, 0)); sc := round(com * r.gross_share::numeric / nullif(tg, 0)); end if;
        acc_g := acc_g + sg; acc_c := acc_c + sc;
        update public.coop_order_shares set gross_share = sg, commission_share = sc, net_share = sg - sc where id = r.id;
      end loop;
    end if;
  elsif p_action = 'marquer_solde' then
    if not sadm or st <> 'avance_payee' then raise exception 'Réservé au super administrateur, solde à payer uniquement'; end if;
    if note is null or char_length(note) < 4 or char_length(note) > 120 or note = o->>'deposit_reference' then raise exception 'Référence du paiement du solde obligatoire (différente de celle de l''avance)'; end if;
    execute format('update public.%I set status = ''paye'', payment_status = ''paye'', deposit_status = ''soldee'', payment_reference = $2, paid_at = now(), updated_at = now() where id = $1', tbl) using p_order, note;
  else
    raise exception 'Action inconnue';
  end if;
  insert into public.audit_logs(user_id, action, table_name, record_id, details) values (uid, 'deposit_' || p_action, tbl, p_order, jsonb_build_object('note', note));
end $$;
revoke all on function public.deposit_order_action(text, uuid, text, text) from public, anon;
grant execute on function public.deposit_order_action(text, uuid, text, text) to authenticated;

-- Faits CFE : avance conservée = vente du seul montant de l'avance ; un remboursement n'est envoyé que si la vente avait été envoyée.
create or replace function public.cfe_fait_marche() returns trigger language plpgsql security definer set search_path = public as $$
declare pl jsonb; kept boolean := new.deposit_status = 'conservee'; k text; orig text;
begin
  if tg_table_name = 'market_orders' then k := 'agrivia:market:' || new.id::text; orig := 'marche'; else k := 'agrivia:coop:' || new.id::text; orig := 'groupee'; end if;
  pl := jsonb_build_object('reference_interne', new.id::text, 'partenaire_ref', new.seller_id::text, 'acheteur_ref', new.buyer_id::text,
    'montant_fcfa', (case when kept then new.deposit_amount else new.gross_amount end)::text,
    'commission_fcfa', (case when kept then new.forfeit_commission else new.commission_amount end)::text,
    'net_partenaire_fcfa', (case when kept then new.forfeit_net else new.seller_net end)::text, 'devise', 'XAF', 'origine', orig);
  if (new.payment_status = 'paye' and old.payment_status is distinct from 'paye') or (kept and old.deposit_status is distinct from 'conservee') then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_paid', pl, k || ':paid') on conflict (idempotency_key) do nothing;
  end if;
  if new.payment_status = 'rembourse' and old.payment_status = 'paye' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_order_refunded', pl, k || ':refunded') on conflict (idempotency_key) do nothing;
  end if;
  if new.payout_status = 'verse' and old.payout_status is distinct from 'verse' then
    insert into public.cfe_outbox(event_type, payload, idempotency_key) values ('shop_payout_made', pl || jsonb_build_object('reference_reversement', new.payout_reference), k || ':payout') on conflict (idempotency_key) do nothing;
  end if;
  return null;
exception when others then raise warning 'cfe_fait_commande: %', sqlerrm; return null;
end $$;
create or replace trigger z_cfe_fait_groupee after update on public.coop_orders for each row execute function public.cfe_fait_marche();

-- Un remboursement Notch par PAIEMENT (avance et solde sont deux paiements distincts).
create unique index if not exists payment_refunds_part_uidx on public.payment_refunds(kind, order_id, payment_reference) where status in ('pending','processing','complete');
drop index if exists public.payment_refunds_active_uidx;
create unique index if not exists coop_payments_ref_uidx on public.coop_payments(provider_reference) where provider_reference is not null;

-- Précommande (avant récolte) autorisée sur les offres « prochainement » et « vente programmée » : avance de 50 %.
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
  if l.id is null or not l.active or l.moderation_status <> 'publiee' or l.status not in ('disponible_maintenant','prochainement','programmee') then raise exception 'Offre indisponible'; end if;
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

-- Notifications : avance, préparation, solde, avance conservée.
create or replace function public.notify_order_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  n jsonb := to_jsonb(new);
  buyer uuid := new.buyer_id;
  seller uuid;
  actor uuid := auth.uid();
  label text;
  amount text;
  st_changed boolean := old.status is distinct from new.status;
  po_changed boolean := old.payout_status is distinct from new.payout_status;
  o jsonb := to_jsonb(old);
  dep text;
begin
  begin
    seller := case when tg_table_name = 'shop_orders' then (n->>'partner_id')::uuid else (n->>'seller_id')::uuid end;
    label := case tg_table_name
               when 'shop_orders' then 'Commande boutique n° '
               when 'market_orders' then 'Commande du marché n° '
               else 'Vente groupée n° ' end || left(new.id::text, 8)
             || coalesce(' (' || left(n->>'product_name', 80) || ')', '');
    amount := replace(to_char(new.gross_amount, 'FM999,999,999,990'), ',', ' ') || ' FCFA';

    dep := replace(to_char(coalesce((n->>'deposit_amount')::bigint, 0), 'FM999,999,999,990'), ',', ' ') || ' FCFA';
    if n->>'preparation_at' is not null and o->>'preparation_at' is null and n->>'ready_at' is null and new.status = 'avance_payee' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Préparation commencée', label || '. L''avance ne peut plus être rendue si vous annulez.', 'warning');
    end if;
    if n->>'ready_at' is not null and o->>'ready_at' is null and new.status = 'avance_payee' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Commande prête : payez le solde', label || '. Payez le solde avant le ' || to_char((n->>'balance_due_at')::timestamptz at time zone 'Africa/Douala', 'DD/MM à HH24:MI') || ', sinon l''avance peut être conservée.', 'warning');
    end if;
    if st_changed and new.status = 'avance_payee' then
      insert into public.notifications(user_id, title, body, type) values
        (seller, 'Avance reçue : commande confirmée', label || ' : avance de ' || dep || '. Préparez la commande, puis marquez-la prête.', 'commercial'),
        (buyer, 'Avance confirmée', label || ' : avance de ' || dep || '. Le solde sera demandé avant l''expédition.', 'commercial');
    elsif st_changed and new.status = 'annulee' and n->>'deposit_status' = 'conservee' then
      insert into public.notifications(user_id, title, body, type) values
        (buyer, 'Commande annulée : avance conservée', label || ' : l''avance de ' || dep || ' revient au producteur.', 'warning'),
        (seller, 'Commande annulée : avance conservée', label || '. L''avance vous sera reversée, moins la commission.', 'commercial');
      insert into public.notifications(user_id, title, body, type)
      select p.id, 'Reversement à effectuer', label || ' : avance conservée de ' || dep || '.', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;
    elsif st_changed and new.status = 'paye' then
      insert into public.notifications(user_id, title, body, type) values
        (seller, 'Commande payée : à expédier', label || ' : ' || amount || '. Préparez la livraison.', 'commercial'),
        (buyer, 'Paiement confirmé', label || ' : ' || amount || '. Le vendeur est prévenu.', 'commercial');
      if tg_table_name = 'coop_orders' then
        insert into public.notifications(user_id, title, body, type)
        select s.owner_id, 'Vente groupée : commande payée',
               label || '. Votre part nette prévue : ' || replace(to_char(sum(s.net_share), 'FM999,999,999,990'), ',', ' ') || ' FCFA.', 'commercial'
        from public.coop_order_shares s
        where s.order_id = new.id and s.owner_id <> seller and s.owner_id <> buyer
        group by s.owner_id;
      end if;

    elsif st_changed and new.status = 'expediee' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Commande expédiée', label || ' est en route.', 'commercial');

    elsif st_changed and new.status = 'livree' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Commande livrée : confirmez la réception', label || '. Vérifiez la marchandise, puis confirmez la réception ou signalez un problème.', 'commercial');

    elsif st_changed and new.status = 'recue' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Réception confirmée', label || '. Le reversement est à effectuer.', 'commercial');
      if old.status = 'litige' then
        insert into public.notifications(user_id, title, body, type)
        values (buyer, 'Litige clos', label || ' : la commande est considérée comme reçue.', 'commercial');
      end if;
      insert into public.notifications(user_id, title, body, type)
      select p.id, 'Reversement à effectuer', label || ' : ' || amount || '.', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;

    elsif st_changed and new.status = 'litige' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Litige signalé', label || '. Ouvrez la commande pour voir le problème. Le reversement est retenu.', 'warning');
      insert into public.notifications(user_id, title, body, type)
      select p.id, 'Litige à traiter', label || ' : ' || amount || '.', 'warning'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;

    elsif st_changed and new.status = 'annulee' then
      -- L'acheteur n'est prévenu que si l'annulation ne vient pas de lui.
      if actor is distinct from buyer then
        insert into public.notifications(user_id, title, body, type)
        values (buyer, 'Commande annulée', label || ' a été annulée sans paiement enregistré.', 'warning');
      end if;

    elsif st_changed and new.status = 'remboursee' then
      if o->>'payment_status' = 'avance' then amount := dep; end if;
      if n->>'deposit_amount' is not null then
        insert into public.notifications(user_id, title, body, type)
        select p.id, 'Argent à rendre à l''acheteur', label || ' : ' || amount || case when n->>'cancel_reason' = 'vendeur_indisponible' then ' (le vendeur n''a pas pu livrer)' when n->>'cancel_reason' = 'recolte_perdue' then ' (récolte perdue)' else '' end || '.', 'warning'
        from public.profiles p where p.role = 'super_admin' and p.id <> buyer;
      end if;
      insert into public.notifications(user_id, title, body, type) values
        (buyer, 'Commande marquée remboursée', label || ' : ' || amount || '. Le retour de l''argent est traité séparément par le prestataire de paiement.', 'warning'),
        (seller, 'Commande remboursée', label || '. N''expédiez pas cette commande.', 'warning');
    end if;

    if po_changed and new.payout_status = 'verse' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Reversement enregistré', label || '. Référence : ' || coalesce(left(new.payout_reference, 80), 'non renseignée') || '.', 'commercial');
    end if;
  exception when others then
    raise warning 'notify_order_change: %', sqlerrm;
  end;
  return new;
end $$;

revoke all on function public.notify_order_change() from public, anon, authenticated;


create or replace trigger y_notify_market_order after update of status, payout_status, preparation_at, ready_at on public.market_orders
  for each row execute function public.notify_order_change();
create or replace trigger y_notify_coop_order after update of status, payout_status, preparation_at, ready_at on public.coop_orders
  for each row execute function public.notify_order_change();
