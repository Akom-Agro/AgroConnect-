-- V4-60 (lot 142) : garantie sur les appels d'offres + numéro de l'acheteur réservé à DulyAgrivia. Additif.
-- Accord avec le promoteur (23/12) : avance 30 % sous 48 h après l'acceptation, complément de 20 % au plus tard
-- 15 jours avant la récolte (50 % d'un coup si la récolte est proche), solde quand la récolte est prête,
-- argent gardé jusqu'à la livraison. Tous les montants sont calculés par la base.

-- ---------------------------------------------------------------------------
-- 1. Réglages
alter table public.deposit_config add column if not exists tender_first_hours integer not null default 48 check (tender_first_hours between 1 and 720);
alter table public.deposit_config add column if not exists tender_second_days integer not null default 15 check (tender_second_days between 1 and 180);
alter table public.cfe_config add column if not exists complement_actif boolean not null default false;

-- ---------------------------------------------------------------------------
-- 2. Proposition : prix au kilo (fixé par le producteur) et date d'acceptation
alter table public.tender_responses add column if not exists price_per_kg bigint;
alter table public.tender_responses add column if not exists accepted_at timestamptz;
alter table public.tender_responses add constraint tender_responses_price_check check (price_per_kg is null or price_per_kg between 1 and 10000000);

-- ---------------------------------------------------------------------------
-- 3. Commande : un accord d'appel d'offres réutilise la commande du marché (paiements, réclamation, reversement)
alter table public.market_orders add column if not exists origin text not null default 'marche';
alter table public.market_orders add column if not exists tender_id uuid references public.tenders(id) on delete set null;
alter table public.market_orders add column if not exists tender_response_id uuid references public.tender_responses(id) on delete set null;
alter table public.market_orders add column if not exists harvest_date date;
alter table public.market_orders add column if not exists first_due_at timestamptz;
alter table public.market_orders add column if not exists second_amount bigint;
alter table public.market_orders add column if not exists second_due_date date;
alter table public.market_orders add column if not exists second_reference text;
alter table public.market_orders add column if not exists second_paid_at timestamptz;
alter table public.market_orders add column if not exists second_reminded_at timestamptz;
alter table public.market_orders add column if not exists second_late_at timestamptz;
alter table public.market_orders add constraint market_orders_origin_check check (origin in ('marche', 'appel_offres'));
alter table public.market_orders add constraint market_orders_second_check check (second_amount is null or second_amount > 0);
alter table public.market_orders drop constraint if exists market_orders_qty_check;
alter table public.market_orders add constraint market_orders_qty_check
  check (qty > 0 and qty <= case when origin = 'appel_offres' then 10000000 else 100000 end);
create unique index if not exists market_orders_tender_response_uni on public.market_orders (tender_response_id) where tender_response_id is not null;
create index if not exists market_orders_tender_idx on public.market_orders (tender_id) where tender_id is not null;

-- ---------------------------------------------------------------------------
-- 4. Numéro de livraison de l'acheteur : visible par lui et par DulyAgrivia, jamais par le vendeur
create table if not exists public.order_contacts (
  kind text not null check (kind in ('market', 'coop')),
  order_id uuid not null,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  phone text not null check (char_length(phone) between 6 and 30),
  created_at timestamptz not null default now(),
  primary key (kind, order_id)
);
alter table public.order_contacts enable row level security;
revoke all on public.order_contacts from anon, authenticated;
grant select on public.order_contacts to authenticated;
create policy order_contacts_select on public.order_contacts for select to authenticated using (buyer_id = auth.uid() or public.is_admin());

create or replace function public.hide_buyer_phone() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.delivery_phone is not null and new.delivery_phone <> 'via DulyAgrivia' then
    insert into public.order_contacts(kind, order_id, buyer_id, phone)
    values (case when tg_table_name = 'market_orders' then 'market' else 'coop' end, new.id, new.buyer_id, new.delivery_phone)
    on conflict (kind, order_id) do update set phone = excluded.phone;
    new.delivery_phone := 'via DulyAgrivia';
  end if;
  new.delivery_address := left(public.mask_contacts(new.delivery_address), 300);
  if new.buyer_note is not null then new.buyer_note := left(public.mask_contacts(new.buyer_note), 500); end if;
  return new;
end $$;
revoke all on function public.hide_buyer_phone() from public, anon, authenticated;
create or replace trigger a_hide_buyer_phone before insert on public.market_orders for each row execute function public.hide_buyer_phone();
create or replace trigger a_hide_buyer_phone before insert on public.coop_orders for each row execute function public.hide_buyer_phone();

-- Commandes déjà enregistrées.
insert into public.order_contacts(kind, order_id, buyer_id, phone)
  select 'market', id, buyer_id, delivery_phone from public.market_orders where delivery_phone <> 'via DulyAgrivia' on conflict do nothing;
insert into public.order_contacts(kind, order_id, buyer_id, phone)
  select 'coop', id, buyer_id, delivery_phone from public.coop_orders where delivery_phone <> 'via DulyAgrivia' on conflict do nothing;
update public.market_orders set delivery_phone = 'via DulyAgrivia' where delivery_phone <> 'via DulyAgrivia';
update public.coop_orders set delivery_phone = 'via DulyAgrivia' where delivery_phone <> 'via DulyAgrivia';

-- ---------------------------------------------------------------------------
-- 5. Règles sur la proposition (le prix n'appartient qu'au producteur ; un accord fige la proposition)
create or replace function public.guard_tender_response() returns trigger language plpgsql security definer set search_path = public as $$
declare t record;
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  select buyer_id, status into t from public.tenders where id = new.tender_id;
  if tg_op = 'INSERT' then
    if t.status is distinct from 'open' then raise exception 'Cet appel d''offres est fermé.'; end if;
    if new.status is distinct from 'pending' then raise exception 'Une proposition ne peut pas être créée déjà acceptée.'; end if;
  else
    if new.tender_id is distinct from old.tender_id or new.producer_id is distinct from old.producer_id then raise exception 'Modification non autorisée.'; end if;
    if t.buyer_id = auth.uid() then
      if (to_jsonb(new) - 'status' - 'refusal_reason' - 'buyer_shares_phone') is distinct from (to_jsonb(old) - 'status' - 'refusal_reason' - 'buyer_shares_phone') then
        raise exception 'L''acheteur peut seulement accepter ou refuser la proposition.';
      end if;
      return new;
    end if;
    if new.status is distinct from old.status then raise exception 'Seul l''acheteur peut accepter ou refuser une proposition.'; end if;
    if old.status = 'accepted' then
      if (to_jsonb(new) - 'producer_shares_phone' - 'actual_planting_date' - 'price_per_kg') is distinct from (to_jsonb(old) - 'producer_shares_phone' - 'actual_planting_date' - 'price_per_kg') then
        raise exception 'Proposition acceptée : seuls le prix (s''il manque) et la date de plantation peuvent changer.';
      end if;
      return new;
    end if;
    if old.status <> 'pending' then raise exception 'Proposition déjà traitée : elle ne peut plus être modifiée.'; end if;
  end if;
  if new.field_id is not null and not exists (select 1 from public.fields fi join public.farms f on f.id = fi.farm_id where fi.id = new.field_id and f.owner_id = auth.uid()) then raise exception 'Ce champ ne vous appartient pas.'; end if;
  if new.herd_id is not null and not exists (select 1 from public.herds h join public.farms f on f.id = h.farm_id where h.id = new.herd_id and f.owner_id = auth.uid()) then raise exception 'Ce troupeau ne vous appartient pas.'; end if;
  return new;
end $$;

create or replace function public.tender_response_deal() returns trigger language plpgsql security definer set search_path = public as $$
declare o_status text;
begin
  if tg_op = 'INSERT' then
    new.accepted_at := case when new.status = 'accepted' then now() end;
    return new;
  end if;
  new.accepted_at := old.accepted_at;
  if new.status is distinct from old.status and new.status = 'accepted' then new.accepted_at := now(); end if;
  select status into o_status from public.market_orders where tender_response_id = old.id;
  if o_status is not null and auth.uid() is not null and new.status is distinct from old.status
     and not (new.status = 'rejected' and o_status = 'annulee') then
    raise exception 'Un accord avec garantie existe : le statut de la proposition ne change plus.';
  end if;
  if new.price_per_kg is distinct from old.price_per_kg then
    if auth.uid() is not null and auth.uid() is distinct from old.producer_id then raise exception 'Seul le producteur fixe son prix.'; end if;
    if o_status is not null then raise exception 'Un accord existe déjà : le prix ne peut plus changer.'; end if;
    if old.status = 'rejected' then raise exception 'Proposition refusée : elle ne peut plus être modifiée.'; end if;
    if old.status = 'accepted' and old.price_per_kg is not null then raise exception 'Proposition acceptée : le prix ne peut plus changer.'; end if;
    -- Le délai de 48 h de l'acheteur commence quand il connaît le prix.
    if old.status = 'accepted' then new.accepted_at := now(); end if;
  end if;
  return new;
end $$;
revoke all on function public.tender_response_deal() from public, anon, authenticated;
create or replace trigger d_tender_response_deal before insert or update on public.tender_responses for each row execute function public.tender_response_deal();

create or replace function public.notify_tender_price() returns trigger language plpgsql security definer set search_path = public as $$
declare v_buyer uuid;
begin
  if new.status = 'accepted' and old.price_per_kg is null and new.price_per_kg is not null and not new.is_demo then
    begin
      select buyer_id into v_buyer from public.tenders where id = new.tender_id;
      insert into public.notifications(user_id, title, body, type) values (v_buyer, 'Prix indiqué : confirmez l''accord',
        'Le producteur a indiqué son prix. Confirmez l''accord et payez l''avance sous 48 h.' || case when new.herd_id is not null then ' (élevage)' else '' end || ' Réf. ' || left(new.id::text, 8) || '.', 'commercial');
    exception when others then raise warning 'notify_tender_price: %', sqlerrm;
    end;
  end if;
  return new;
end $$;
revoke all on function public.notify_tender_price() from public, anon, authenticated;
create or replace trigger on_tender_response_price after update on public.tender_responses for each row execute function public.notify_tender_price();

create or replace function public.notify_tender_response_decision() returns trigger language plpgsql security definer set search_path = public as $$
declare v_tail text; v_lapsed boolean;
begin
  if new.status is distinct from old.status and new.status in ('accepted','rejected') then
    v_tail := case when new.herd_id is not null then ' (élevage)' else '' end || ' Réf. ' || left(new.id::text, 8) || '.';
    v_lapsed := new.status = 'rejected' and coalesce(new.refusal_reason, '') like any (array['Avance non payée%', 'Accord annulé%']);
    insert into public.notifications(user_id,title,body,type) values(new.producer_id,
      case when new.status='accepted' then 'Proposition acceptée' when v_lapsed then 'Accord annulé : avance non payée' else 'Proposition refusée' end,
      case when new.status='accepted' and new.price_per_kg is null then 'Votre proposition a été acceptée. Indiquez votre prix au kilo sur la proposition pour que l''acheteur paie l''avance.'
           when new.status='accepted' then 'Votre proposition a été acceptée. L''acheteur doit maintenant confirmer et payer l''avance sous 48 h.'
           when v_lapsed then rtrim(new.refusal_reason, ' .') || '. Vous pouvez vendre ailleurs.'
           else 'Votre proposition a été refusée par l''acheteur.' || coalesce(' Motif : ' || rtrim(new.refusal_reason, ' .') || '.', '') end
      || v_tail, 'commercial');
    if new.status = 'accepted' and not new.is_demo then
      begin
        insert into public.notifications(user_id,title,body,type)
          select p.id, 'Mise en relation à faire', 'Une proposition vient d''être acceptée : suivez l''accord entre l''acheteur et le producteur.' || v_tail, 'commercial'
            from public.profiles p where p.role = 'super_admin';
      exception when others then raise warning 'notification au modérateur : %', sqlerrm;
      end;
    end if;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- 6. Calcul de l'accord et ouverture par l'acheteur
create or replace function public._tender_terms(p_response uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r public.tender_responses; t public.tenders; c public.deposit_config;
  vol bigint; gross bigint; mini bigint; first_amt bigint; second_amt bigint; full_amt bigint; harvest date; due2 date;
  today date := (now() at time zone 'Africa/Douala')::date; first_due timestamptz; label text; rate numeric;
begin
  select * into r from public.tender_responses where id = p_response;
  if r.id is null then raise exception 'Proposition introuvable'; end if;
  select * into t from public.tenders where id = r.tender_id;
  if auth.uid() is null or not (auth.uid() in (t.buyer_id, r.producer_id) or coalesce(public.is_admin(), false)) then raise exception 'Proposition introuvable'; end if;
  if r.status <> 'accepted' then raise exception 'La proposition doit d''abord être acceptée.'; end if;
  if r.price_per_kg is null then raise exception 'Le producteur n''a pas encore indiqué son prix au kilo.'; end if;
  select * into c from public.deposit_config where id = 1;
  if c.id is null or not c.enabled then raise exception 'La garantie n''est pas disponible pour le moment.'; end if;
  mini := coalesce(c.min_payment, 100);
  vol := floor(r.offered_volume_kg);
  if vol < 1 or vol > 10000000 then raise exception 'Quantité non prise en charge.'; end if;
  gross := r.price_per_kg * vol;
  harvest := coalesce(r.planting_harvest_date, r.field_harvest_date, r.estimated_harvest_date, t.delivery_from, t.delivery_to);
  first_amt := ceil(gross * c.rate_ready / 100.0);
  full_amt := ceil(gross * c.rate_preorder / 100.0);
  second_amt := full_amt - first_amt;
  due2 := harvest - c.tender_second_days;
  rate := c.rate_ready;
  -- Récolte proche (ou inconnue), ou montants trop petits : une seule avance.
  if harvest is null or due2 <= today + 2 or first_amt < mini or second_amt < mini then
    first_amt := full_amt; second_amt := null; due2 := null; rate := c.rate_preorder;
  end if;
  if gross < mini or first_amt < mini or gross - first_amt - coalesce(second_amt, 0) < mini then
    raise exception 'Montant trop faible. Chaque paiement en ligne doit être d''au moins % FCFA.', mini;
  end if;
  first_due := coalesce(r.accepted_at, now()) + make_interval(hours => c.tender_first_hours);
  select name into label from public.crops where id = t.crop_id;
  if label is null then select name into label from public.livestock_types where id = t.livestock_type_id; end if;
  return jsonb_build_object('response_id', r.id, 'tender_id', t.id, 'buyer_id', t.buyer_id, 'seller_id', r.producer_id,
    'product', coalesce(label, 'Produit'), 'qty', vol, 'price', r.price_per_kg, 'gross', gross, 'harvest', harvest,
    'rate', rate, 'first', first_amt, 'second', second_amt, 'second_due', due2, 'balance', gross - first_amt - coalesce(second_amt, 0),
    'first_due', first_due, 'expired', first_due <= now(), 'demo', r.is_demo or coalesce(t.is_demo, false),
    'balance_hours', c.balance_hours, 'second_days', c.tender_second_days);
end $$;
revoke all on function public._tender_terms(uuid) from public, anon, authenticated;

create or replace function public.tender_deal_preview(p_response uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select public._tender_terms(p_response) $$;
revoke all on function public.tender_deal_preview(uuid) from public, anon;
grant execute on function public.tender_deal_preview(uuid) to authenticated;

create or replace function public.tender_deal_open(p_response uuid, p_address text, p_phone text, p_accept boolean) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); d jsonb; com record; gross bigint; com_amt bigint; oid uuid;
  addr text := btrim(coalesce(p_address, '')); tel text := btrim(coalesce(p_phone, ''));
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  perform 1 from public.tender_responses where id = p_response for update;
  d := public._tender_terms(p_response);
  if (d->>'buyer_id')::uuid <> uid then raise exception 'Seul l''acheteur de cet appel d''offres peut confirmer l''accord.'; end if;
  if (d->>'seller_id')::uuid = uid then raise exception 'Vous ne pouvez pas acheter votre propre production.'; end if;
  if not exists (select 1 from public.profiles where id = uid and role <> 'ouvrier') then raise exception 'Action non autorisée.'; end if;
  if (d->>'demo')::boolean then raise exception 'Appel de démonstration : aucun paiement possible.'; end if;
  if p_accept is not true then raise exception 'Acceptez les conditions de l''accord.'; end if;
  if char_length(addr) < 5 or char_length(addr) > 300 then raise exception 'Indiquez le lieu de livraison (5 à 300 caractères).'; end if;
  if tel !~ '^\+?[0-9 .-]{8,20}$' then raise exception 'Indiquez un numéro de téléphone valide.'; end if;
  if exists (select 1 from public.market_orders where tender_response_id = p_response) then raise exception 'Un accord existe déjà pour cette proposition.'; end if;
  if (d->>'expired')::boolean then raise exception 'Le délai pour confirmer l''accord est dépassé.'; end if;
  gross := (d->>'gross')::bigint;
  select * into com from public.compute_commission_rate('vente_producteur', null, (d->>'seller_id')::uuid, gross, current_date);
  com_amt := round(gross * coalesce(com.rate, 7) / 100.0);
  insert into public.market_orders(buyer_id, seller_id, listing_id, product_name, sale_unit, unit_weight_kg, unit_price, qty,
      gross_amount, commission_rate, commission_amount, seller_net, commission_rule_id, delivery_address, delivery_phone,
      origin, tender_id, tender_response_id, harvest_date, first_due_at, deposit_rate, deposit_amount, deposit_status, second_amount, second_due_date)
  values (uid, (d->>'seller_id')::uuid, null, left(d->>'product', 200), 'kg', 1, (d->>'price')::bigint, (d->>'qty')::integer,
      gross, coalesce(com.rate, 7), com_amt, gross - com_amt, com.rule_id, addr, tel,
      'appel_offres', (d->>'tender_id')::uuid, p_response, (d->>'harvest')::date, (d->>'first_due')::timestamptz,
      (d->>'rate')::numeric, (d->>'first')::bigint, 'a_payer', (d->>'second')::bigint, (d->>'second_due')::date)
  returning id into oid;
  begin
    insert into public.notifications(user_id, title, body, type) values ((d->>'seller_id')::uuid, 'Accord confirmé : attendez l''avance',
      (d->>'product') || ' : l''acheteur doit payer l''avance avant le ' || to_char((d->>'first_due')::timestamptz at time zone 'Africa/Douala', 'DD/MM à HH24:MI')
      || '. N''engagez pas de frais avant le message « Avance reçue ». Réf. ' || left(p_response::text, 8) || '.', 'commercial');
  exception when others then raise warning 'tender_deal_open: %', sqlerrm;
  end;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (uid, 'tender_deal_open', 'market_orders', oid, jsonb_build_object('response_id', p_response, 'gross', gross));
  return oid;
end $$;
revoke all on function public.tender_deal_open(uuid, text, text, boolean) from public, anon;
grant execute on function public.tender_deal_open(uuid, text, text, boolean) to authenticated;

-- Situation des accords (le producteur ne voit la commande qu'après paiement : ici, seulement l'état et les montants).
create or replace function public.tender_deals(p_responses uuid[]) returns table(response_id uuid, order_id uuid, status text, deposit_status text,
  first_due_at timestamptz, gross_amount bigint, deposit_amount bigint, second_amount bigint, second_due_date date, second_paid_at timestamptz, cancel_reason text)
language sql stable security definer set search_path = public as $$
  select o.tender_response_id, o.id, o.status, o.deposit_status, o.first_due_at, o.gross_amount, o.deposit_amount, o.second_amount, o.second_due_date, o.second_paid_at, o.cancel_reason
  from public.market_orders o
  where auth.uid() is not null and coalesce(cardinality(p_responses), 0) <= 500 and o.tender_response_id = any (p_responses)
    and (o.buyer_id = auth.uid() or o.seller_id = auth.uid() or coalesce(public.is_admin(), false)) $$;
revoke all on function public.tender_deals(uuid[]) from public, anon;
grant execute on function public.tender_deals(uuid[]) to authenticated;

-- L'avance d'un accord est calculée par tender_deal_open, pas par le déclencheur du marché.
create or replace function public.set_order_deposit() returns trigger language plpgsql security definer set search_path = public as $$
declare c public.deposit_config; pre boolean := false; dep bigint; rate numeric;
begin
  if tg_table_name = 'market_orders' then
    if (to_jsonb(new) ->> 'origin') = 'appel_offres' then return new; end if;
  end if;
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

-- ---------------------------------------------------------------------------
-- 7. Paiements : avance, complément, solde
create or replace function public._order_mark_paid(p_table text, p_order uuid, p_ref text, p_amount bigint) returns text
language plpgsql security definer set search_path = public as $$
declare o jsonb; ref text := left(btrim(coalesce(p_ref, '')), 120); st text; dep bigint; gross bigint; kind text; res text; enough boolean;
  sec bigint; pend2 boolean; tender boolean; label text;
begin
  if p_table not in ('market_orders','coop_orders') then return 'introuvable'; end if;
  execute format('select to_jsonb(t) from public.%I t where id = $1 for update', p_table) into o using p_order;
  if o is null then return 'introuvable'; end if;
  if char_length(ref) < 4 then return case when o->>'payment_status' = 'paye' then 'deja_paye' else 'reference_invalide' end; end if;
  if ref = o->>'deposit_reference' or ref = o->>'payment_reference' or ref = o->>'second_reference' then return 'deja_paye'; end if;
  st := o->>'status'; dep := (o->>'deposit_amount')::bigint; gross := (o->>'gross_amount')::bigint;
  tender := coalesce(o->>'origin', '') = 'appel_offres';
  sec := (o->>'second_amount')::bigint; pend2 := tender and sec is not null and o->>'second_paid_at' is null;
  if o->>'payment_status' = 'paye' then res := 'doublon_a_rembourser';
  elsif st not in ('cree','avance_payee') then res := 'etat_incompatible';
  elsif not coalesce((st = 'cree' and (p_amount = gross or p_amount = coalesce(dep, gross)))
      or (st = 'avance_payee' and (p_amount = gross - dep or (pend2 and p_amount = sec))), false) then res := 'montant_different';
  elsif st = 'cree' and not tender and (o->>'created_at')::timestamptz <= now() - interval '24 hours' then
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
    -- Accord d'appel d'offres : le producteur s'engage dès l'avance, elle ne peut plus être reprise par l'acheteur.
    if tender then update public.market_orders set preparation_at = now() where id = p_order; end if;
  elsif st = 'avance_payee' and pend2 and p_amount = sec then
    kind := 'complement';
    update public.market_orders set deposit_amount = dep + sec, deposit_rate = round((dep + sec) * 100.0 / gross), second_reference = ref, second_paid_at = now(), updated_at = now() where id = p_order;
    begin
      label := 'Commande du marché n° ' || left(p_order::text, 8) || ' (' || left(o->>'product_name', 80) || ')';
      insert into public.notifications(user_id, title, body, type) values
        ((o->>'seller_id')::uuid, 'Complément d''avance reçu', label || ' : ' || sec || ' FCFA de plus sont gardés pour vous.', 'commercial'),
        ((o->>'buyer_id')::uuid, 'Complément confirmé', label || ' : ' || sec || ' FCFA. Le solde sera demandé quand la récolte sera prête.', 'commercial');
    exception when others then raise warning 'complement: %', sqlerrm;
    end;
  else
    kind := case when st = 'cree' then 'total' else 'solde' end;
    execute format('update public.%I set status = ''paye'', payment_status = ''paye'', deposit_status = case when deposit_amount is null then ''aucune'' else ''soldee'' end, payment_reference = $2, paid_at = now(), updated_at = now() where id = $1', p_table) using p_order, ref;
  end if;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (null, case when p_table = 'market_orders' then 'market_paid_online' else 'coop_paid_online' end, p_table, p_order, jsonb_build_object('reference', ref, 'amount', p_amount, 'part', kind));
  return 'ok';
end $$;
revoke all on function public._order_mark_paid(text, uuid, text, bigint) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 8. Défaillances
-- Accord annulé avant toute avance : la proposition est libérée.
create or replace function public.tender_deal_closed() returns trigger language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.origin <> 'appel_offres' then return new; end if;
  if old.status = 'cree' and new.status = 'annulee' and new.tender_response_id is not null then
    begin
      update public.tender_responses set status = 'rejected',
        refusal_reason = case when new.cancel_reason = 'avance_non_payee' then 'Avance non payée dans le délai : accord annulé' else 'Accord annulé par l''acheteur avant le paiement de l''avance' end
      where id = new.tender_response_id and status = 'accepted';
    exception when others then raise warning 'tender_deal_closed: %', sqlerrm;
    end;
  end if;
  if new.cancel_reason = 'vendeur_indisponible' and old.cancel_reason is distinct from new.cancel_reason then
    begin
      select count(*) into n from public.market_orders where seller_id = new.seller_id and origin = 'appel_offres' and cancel_reason = 'vendeur_indisponible';
      insert into public.notifications(user_id, title, body, type)
      select p.id, case when n >= 2 then 'Producteur à suspendre ?' else 'Producteur défaillant sur un accord' end,
        'Commande du marché n° ' || left(new.id::text, 8) || ' : le producteur n''a pas pu livrer (' || n || ' fois). L''acheteur doit être remboursé.', 'warning'
      from public.profiles p where p.role = 'super_admin';
    exception when others then raise warning 'tender_deal_closed: %', sqlerrm;
    end;
  end if;
  return new;
end $$;
revoke all on function public.tender_deal_closed() from public, anon, authenticated;
create or replace trigger w_tender_deal_closed after update of status on public.market_orders for each row execute function public.tender_deal_closed();

-- Complément non payé dans le délai : le producteur peut mettre fin à l'accord et garder l'avance.
create or replace function public.tender_deal_stop_unpaid(p_order uuid) returns void language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); o public.market_orders; com bigint;
  today date := (now() at time zone 'Africa/Douala')::date;
begin
  if uid is null then raise exception 'Connexion requise'; end if;
  select * into o from public.market_orders where id = p_order for update;
  if o.id is null or not (o.seller_id = uid or coalesce(public.is_admin(), false)) then raise exception 'Commande introuvable'; end if;
  if o.origin <> 'appel_offres' or o.status <> 'avance_payee' or o.second_amount is null or o.second_paid_at is not null or o.ready_at is not null then
    raise exception 'Action impossible'; end if;
  if today <= o.second_due_date then raise exception 'Le délai du complément n''est pas terminé (jusqu''au %).', to_char(o.second_due_date, 'DD/MM/YYYY'); end if;
  if exists (select 1 from public.market_payments where order_id = p_order and status = 'pending' and provider_reference is not null
      and provider_reference is distinct from o.deposit_reference and created_at > now() - interval '30 minutes') then
    raise exception 'Un paiement est en cours : réessayez dans 30 minutes.'; end if;
  com := round(o.deposit_amount * o.commission_rate / 100.0);
  update public.market_orders set status = 'annulee', deposit_status = 'conservee', cancel_reason = 'complement_non_paye', forfeit_commission = com,
    forfeit_net = o.deposit_amount - com, payout_status = case when o.deposit_amount - com > 0 then 'a_verser' else 'non_du' end, updated_at = now() where id = o.id;
  insert into public.audit_logs(user_id, action, table_name, record_id, details) values (uid, 'tender_deal_stop_unpaid', 'market_orders', o.id, '{}'::jsonb);
end $$;
revoke all on function public.tender_deal_stop_unpaid(uuid) from public, anon;
grant execute on function public.tender_deal_stop_unpaid(uuid) to authenticated;

-- Chaque heure : délais de l'avance et rappels du complément.
create or replace function public.tender_deals_tick() returns integer language plpgsql security definer set search_path = public as $$
declare r record; n int := 0; hrs int; label text; today date := (now() at time zone 'Africa/Douala')::date;
begin
  select coalesce(max(tender_first_hours), 48) into hrs from public.deposit_config;
  -- Accord confirmé mais avance non payée (24 h de plus si un paiement lancé attend sa confirmation).
  for r in select o.id from public.market_orders o
    where o.origin = 'appel_offres' and o.status = 'cree' and o.payment_status = 'a_payer' and o.first_due_at < now()
      and (o.first_due_at < now() - interval '24 hours'
        or not exists (select 1 from public.market_payments p where p.order_id = o.id and p.status = 'pending' and p.provider_reference is not null))
    for update of o skip locked
  loop
    update public.market_orders set status = 'annulee', cancel_reason = 'avance_non_payee', updated_at = now() where id = r.id;
    n := n + 1;
  end loop;
  -- Proposition acceptée avec un prix, mais accord jamais confirmé par l'acheteur.
  for r in select tr.id, tr.tender_id from public.tender_responses tr
    where tr.status = 'accepted' and tr.price_per_kg is not null and not tr.is_demo and tr.accepted_at < now() - make_interval(hours => hrs)
      and not exists (select 1 from public.market_orders o where o.tender_response_id = tr.id)
    for update of tr skip locked
  loop
    update public.tender_responses set status = 'rejected', refusal_reason = 'Avance non payée dans le délai : accord annulé' where id = r.id;
    begin
      insert into public.notifications(user_id, title, body, type)
      select t.buyer_id, 'Accord annulé : avance non payée', 'Le délai pour confirmer l''accord est dépassé. Réf. ' || left(r.id::text, 8) || '.', 'warning'
      from public.tenders t where t.id = r.tender_id;
    exception when others then raise warning 'tender_deals_tick: %', sqlerrm;
    end;
    n := n + 1;
  end loop;
  for r in select * from public.market_orders o
    where o.origin = 'appel_offres' and o.status = 'avance_payee' and o.second_amount is not null and o.second_paid_at is null and o.ready_at is null
  loop
    label := 'Commande du marché n° ' || left(r.id::text, 8) || ' (' || left(r.product_name, 80) || ')';
    if r.second_reminded_at is null and r.second_due_date - today between 0 and 3 then
      insert into public.notifications(user_id, title, body, type) values (r.buyer_id, 'Complément d''avance à payer',
        label || ' : ' || r.second_amount || ' FCFA au plus tard le ' || to_char(r.second_due_date, 'DD/MM') || ', sinon l''accord peut être annulé et l''avance conservée.', 'warning');
      update public.market_orders set second_reminded_at = now() where id = r.id;
    elsif r.second_late_at is null and today > r.second_due_date then
      insert into public.notifications(user_id, title, body, type) values
        (r.seller_id, 'Complément non payé', label || ' : le délai est passé. Vous pouvez attendre, ou annuler et garder l''avance.', 'warning'),
        (r.buyer_id, 'Complément en retard', label || ' : payez ' || r.second_amount || ' FCFA maintenant, sinon le producteur peut annuler et garder l''avance.', 'warning');
      update public.market_orders set second_late_at = now() where id = r.id;
    end if;
  end loop;
  return n;
end $$;
revoke all on function public.tender_deals_tick() from public, anon, authenticated;
select cron.schedule('tender-deals-tick', '12 * * * *', 'select public.tender_deals_tick()');

-- ---------------------------------------------------------------------------
-- 9. CFE : le complément est un fait à part (ÉTEINT tant que docs/cfe_migration_14 n'est pas appliquée).
alter table public.cfe_outbox drop constraint if exists cfe_outbox_event_type_check;
alter table public.cfe_outbox add constraint cfe_outbox_event_type_check check (event_type = any (array[
  'pro_payment_confirmed','pro_payment_refunded','shop_order_paid','shop_order_refunded','shop_payout_made',
  'sale_commission_due','sale_commission_paid','sale_commission_cancelled','order_deposit_paid','order_deposit_refunded','order_deposit_topup']));

create or replace function public.cfe_fait_avance() returns trigger language plpgsql security definer set search_path = public as $$
declare k text; orig text; n jsonb := to_jsonb(new); o jsonb := to_jsonb(old); premier bigint; envoye boolean;
begin
  if tg_table_name = 'market_orders' then k := 'agrivia:market:' || new.id::text; orig := 'marche';
  else k := 'agrivia:coop:' || new.id::text; orig := 'groupee'; end if;
  if new.deposit_status = 'versee' and old.deposit_status is distinct from 'versee'
     and coalesce((select avances_actif from public.cfe_config where id = 1), false) then
    insert into public.cfe_outbox(event_type, payload, idempotency_key)
    values ('order_deposit_paid', public._cfe_payload_avance(new.id, new.seller_id, new.buyer_id, new.deposit_amount, orig), k || ':deposit')
    on conflict (idempotency_key) do nothing;
  end if;
  if n->>'second_paid_at' is not null and o->>'second_paid_at' is null
     and coalesce((select complement_actif from public.cfe_config where id = 1), false)
     and exists (select 1 from public.cfe_outbox where idempotency_key = k || ':deposit') then
    insert into public.cfe_outbox(event_type, payload, idempotency_key)
    values ('order_deposit_topup', public._cfe_payload_avance(new.id, new.seller_id, new.buyer_id, (n->>'second_amount')::bigint, orig), k || ':deposit2')
    on conflict (idempotency_key) do nothing;
  end if;
  -- Avance rendue : envoyée seulement si sa réception avait été envoyée.
  if new.payment_status = 'rembourse' and old.payment_status = 'avance'
     and exists (select 1 from public.cfe_outbox where idempotency_key = k || ':deposit') then
    insert into public.cfe_outbox(event_type, payload, idempotency_key)
    values ('order_deposit_refunded', public._cfe_payload_avance(new.id, new.seller_id, new.buyer_id, new.deposit_amount, orig), k || ':deposit_refunded')
    on conflict (idempotency_key) do nothing;
  end if;
  return null;
exception when others then raise warning 'cfe_fait_avance: %', sqlerrm; return null;
end $$;
revoke all on function public.cfe_fait_avance() from public, anon, authenticated;

create or replace function public.cfe_activer_complements() returns integer language plpgsql security definer set search_path = public as $$
declare a integer;
begin
  update public.cfe_config set complement_actif = true, updated_at = now() where id = 1;
  insert into public.cfe_outbox(event_type, payload, idempotency_key)
  select 'order_deposit_topup', public._cfe_payload_avance(id, seller_id, buyer_id, second_amount, 'marche'), 'agrivia:market:' || id::text || ':deposit2'
  from public.market_orders where deposit_status = 'versee' and second_paid_at is not null on conflict (idempotency_key) do nothing;
  get diagnostics a = row_count;
  return a;
end $$;
revoke all on function public.cfe_activer_complements() from public, anon, authenticated;
