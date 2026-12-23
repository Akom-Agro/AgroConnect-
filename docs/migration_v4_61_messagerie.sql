-- Lot duly-143 / V4-61 : messagerie gérée par DulyAgrivia.
-- Une conversation par affaire (proposition d'appel d'offres, commande du marché, vente groupée) et une
-- conversation directe entre chaque utilisateur et DulyAgrivia. DulyAgrivia (administrateur) voit tout.
-- Les numéros, e-mails et liens WhatsApp / Telegram écrits par les utilisateurs sont masqués.
-- Aucune table n'est lisible ou modifiable directement : tout passe par les fonctions ci-dessous.
-- Additif et idempotent.

create table if not exists public.chat_threads (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('support','tender','market','coop')),
  ref_id uuid not null,
  buyer_id uuid not null references public.profiles(id) on delete cascade,   -- « support » : l'utilisateur
  seller_id uuid references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  closed boolean not null default false,
  created_at timestamptz not null default now(),
  last_message_at timestamptz,
  unique (kind, ref_id)
);
create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.chat_threads(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  author_role text not null check (author_role in ('acheteur','producteur','membre','dulyagrivia')),
  body text check (body is null or char_length(body) <= 1100),
  photo_path text check (photo_path is null or char_length(photo_path) <= 200),
  masked boolean not null default false,
  hidden boolean not null default false,
  created_at timestamptz not null default clock_timestamp(),
  check (body is not null or photo_path is not null)
);
create table if not exists public.chat_reads (
  thread_id uuid not null references public.chat_threads(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  last_read_at timestamptz not null default clock_timestamp(),
  primary key (thread_id, user_id)
);
create table if not exists public.chat_reports (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.chat_messages(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (char_length(reason) between 3 and 300),
  created_at timestamptz not null default now(),
  handled_at timestamptz,
  unique (message_id, reporter_id)
);
create index if not exists chat_messages_thread_idx on public.chat_messages(thread_id, created_at);
create index if not exists chat_messages_author_idx on public.chat_messages(author_id, created_at);
create index if not exists chat_messages_photo_idx on public.chat_messages(photo_path) where photo_path is not null;
create index if not exists chat_threads_buyer_idx on public.chat_threads(buyer_id);
create index if not exists chat_threads_seller_idx on public.chat_threads(seller_id);

alter table public.chat_threads enable row level security;
alter table public.chat_messages enable row level security;
alter table public.chat_reads enable row level security;
alter table public.chat_reports enable row level security;
revoke all on public.chat_threads, public.chat_messages, public.chat_reads, public.chat_reports from anon, authenticated;

-- Le vendeur d'une commande ne participe qu'après un paiement (même règle que la lecture de la commande).
create or replace function public._chat_seller_ok(t public.chat_threads) returns boolean
language sql stable security definer set search_path to 'public' as $$
  select case t.kind
    when 'market' then exists (select 1 from public.market_orders o where o.id = t.ref_id
      and (o.paid_at is not null or o.deposit_paid_at is not null or o.payment_status <> 'a_payer'))
    when 'coop' then exists (select 1 from public.coop_orders o where o.id = t.ref_id
      and (o.paid_at is not null or o.deposit_paid_at is not null or o.payment_status <> 'a_payer'))
    else true end;
$$;
revoke all on function public._chat_seller_ok(public.chat_threads) from public, anon, authenticated;

-- Rôle de l'appelant dans une conversation ; null = aucun accès.
create or replace function public._chat_role(t public.chat_threads) returns text
language plpgsql stable security definer set search_path to 'public' as $$
declare uid uuid := auth.uid();
begin
  if uid is null then return null; end if;
  if exists (select 1 from public.profiles where id = uid and role in ('ouvrier','worker')) then return null; end if;
  if uid = t.buyer_id then return case when t.kind = 'support' then 'membre' else 'acheteur' end; end if;
  if uid = t.seller_id and public._chat_seller_ok(t) then return 'producteur'; end if;
  if public.is_admin() then return 'dulyagrivia'; end if;
  return null;
end $$;
revoke all on function public._chat_role(public.chat_threads) from public, anon, authenticated;

create or replace function public.chat_open(p_kind text, p_ref uuid) returns uuid
language plpgsql security definer set search_path to 'public' as $$
declare uid uuid := auth.uid(); adm boolean; v_buyer uuid; v_seller uuid; v_title text; v_id uuid; r record; v_kind text := p_kind; v_ref uuid := p_ref;
begin
  if uid is null then raise exception 'Connexion requise.'; end if;
  if exists (select 1 from public.profiles where id = uid and role in ('ouvrier','worker')) then raise exception 'La messagerie n''est pas ouverte aux comptes ouvriers.'; end if;
  adm := public.is_admin();
  if v_kind in ('market','coop') then
    if v_kind = 'market' then
      select buyer_id, seller_id, product_name, origin, tender_response_id, paid_at, deposit_paid_at, payment_status into r from public.market_orders where id = v_ref;
    else
      select buyer_id, seller_id, product_name, null::text as origin, null::uuid as tender_response_id, paid_at, deposit_paid_at, payment_status into r from public.coop_orders where id = v_ref;
    end if;
    if r.buyer_id is null then raise exception 'Commande introuvable.'; end if;
    if not (adm or uid = r.buyer_id or (uid = r.seller_id and (r.paid_at is not null or r.deposit_paid_at is not null or r.payment_status <> 'a_payer'))) then
      raise exception 'Vous ne pouvez pas ouvrir cette conversation.';
    end if;
    -- Une affaire née d'un appel d'offres garde une seule conversation : celle de la proposition.
    if r.tender_response_id is not null then v_kind := 'tender'; v_ref := r.tender_response_id;
    else
      v_buyer := r.buyer_id; v_seller := r.seller_id;
      v_title := case v_kind when 'market' then 'Commande du marché : ' else 'Vente groupée : ' end || coalesce(r.product_name, 'produit');
    end if;
  end if;
  if v_kind = 'tender' then
    select t.buyer_id, x.producer_id as seller_id, x.status, coalesce(c.name, l.name, 'produit') as name into r
      from public.tender_responses x join public.tenders t on t.id = x.tender_id
      left join public.crops c on c.id = t.crop_id left join public.livestock_types l on l.id = t.livestock_type_id
      where x.id = v_ref;
    if r.buyer_id is null then raise exception 'Proposition introuvable.'; end if;
    if not (adm or uid = r.buyer_id or uid = r.seller_id) then raise exception 'Vous ne pouvez pas ouvrir cette conversation.'; end if;
    if r.status = 'rejected' and not adm and not exists (select 1 from public.chat_threads where kind = 'tender' and ref_id = v_ref) then
      raise exception 'Cette proposition a été refusée.';
    end if;
    v_buyer := r.buyer_id; v_seller := r.seller_id; v_title := 'Appel d''offres : ' || r.name;
  elsif v_kind = 'support' then
    if v_ref <> uid and not adm then raise exception 'Vous ne pouvez pas ouvrir cette conversation.'; end if;
    if not exists (select 1 from public.profiles where id = v_ref and role not in ('ouvrier','worker')) then raise exception 'Compte introuvable.'; end if;
    v_buyer := v_ref; v_seller := null; v_title := 'DulyAgrivia';
  elsif v_kind is null or v_kind not in ('market','coop') then
    raise exception 'Conversation inconnue.';
  end if;
  insert into public.chat_threads(kind, ref_id, buyer_id, seller_id, title)
  values (v_kind, v_ref, v_buyer, v_seller, left(v_title, 120)) on conflict (kind, ref_id) do nothing;
  select id into v_id from public.chat_threads where kind = v_kind and ref_id = v_ref;
  return v_id;
end $$;

create or replace function public.chat_send(p_thread uuid, p_body text, p_photo text default null) returns uuid
language plpgsql security definer set search_path to 'public' as $$
declare uid uuid := auth.uid(); t public.chat_threads; me text; v_body text := nullif(btrim(p_body, E' \t\r\n'), ''); v_clean text; v_masked boolean := false; v_id uuid; v_ref text; dest uuid;
begin
  select * into t from public.chat_threads where id = p_thread for update;
  me := case when t.id is null then null else public._chat_role(t) end;
  if me is null then raise exception 'Conversation inaccessible.'; end if;
  if t.closed and not public.is_admin() then raise exception 'Cette conversation est fermée par DulyAgrivia.'; end if;
  if t.kind = 'tender' and me <> 'dulyagrivia' and not public.is_admin()
     and exists (select 1 from public.tender_responses where id = t.ref_id and status = 'rejected') then
    raise exception 'Cette proposition a été refusée : écrivez à DulyAgrivia.';
  end if;
  if v_body is not null and char_length(v_body) > 1000 then raise exception 'Message trop long (1 000 caractères au plus).'; end if;
  if p_photo is not null then
    if p_photo !~ ('^' || uid::text || '/[0-9a-f-]{36}\.jpg$')
       or not exists (select 1 from storage.objects where bucket_id = 'chat-photos' and name = p_photo)
       or exists (select 1 from public.chat_messages where photo_path = p_photo) then
      raise exception 'Photo non reçue. Réessayez.';
    end if;
  end if;
  if v_body is null and p_photo is null then raise exception 'Écrivez un message ou ajoutez une photo.'; end if;
  if (select count(*) from public.chat_messages where author_id = uid and created_at > now() - interval '10 minutes') >= (case when me = 'dulyagrivia' then 200 else 30 end) then
    raise exception 'Trop de messages en peu de temps. Attendez quelques minutes.';
  end if;
  if v_body is not null and me <> 'dulyagrivia' then
    v_clean := public.mask_contacts(v_body);
    v_masked := v_clean is distinct from v_body;
    v_body := v_clean;
  end if;
  insert into public.chat_messages(thread_id, author_id, author_role, body, photo_path, masked)
  values (t.id, uid, me, v_body, p_photo, v_masked) returning id into v_id;
  update public.chat_threads set last_message_at = clock_timestamp() where id = t.id;
  insert into public.chat_reads(thread_id, user_id, last_read_at) values (t.id, uid, clock_timestamp())
  on conflict (thread_id, user_id) do update set last_read_at = excluded.last_read_at;
  -- Une seule notification non lue par conversation et par personne. Un échec ne bloque jamais le message.
  begin
    v_ref := 'Réf. ' || left(t.id::text, 8) || '.';
    for dest in
      select distinct x.u from (
        select t.buyer_id as u
        union all select t.seller_id where public._chat_seller_ok(t)
        union all select p.id from public.profiles p where p.role = 'super_admin'
      ) x where x.u is not null and x.u <> uid
    loop
      if not exists (select 1 from public.notifications n where n.user_id = dest and n.read_at is null and n.title = 'Nouveau message' and n.body like '%' || v_ref) then
        insert into public.notifications(user_id, title, body, type)
        values (dest, 'Nouveau message', 'Conversation « ' || t.title || ' ». ' || v_ref, 'commercial');
      end if;
    end loop;
  exception when others then raise warning 'chat_send notification: %', sqlerrm;
  end;
  return v_id;
end $$;

create or replace function public.chat_thread(p_thread uuid) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare uid uuid := auth.uid(); t public.chat_threads; me text; adm boolean; msgs jsonb; who text;
begin
  select * into t from public.chat_threads where id = p_thread;
  me := case when t.id is null then null else public._chat_role(t) end;
  if me is null then raise exception 'Conversation inaccessible.'; end if;
  adm := public.is_admin();
  select coalesce(jsonb_agg(x.j order by x.created_at), '[]'::jsonb) into msgs from (
    select m.created_at, jsonb_build_object(
      'id', m.id, 'mine', m.author_id = uid, 'from', m.author_role, 'at', m.created_at,
      'body', case when m.hidden and not adm then null else m.body end,
      'photo', case when m.hidden and not adm then null else m.photo_path end,
      'masked', m.masked, 'hidden', m.hidden,
      'reported', case when adm then exists (select 1 from public.chat_reports r where r.message_id = m.id and r.handled_at is null)
                       else exists (select 1 from public.chat_reports r where r.message_id = m.id and r.reporter_id = uid) end,
      'reason', case when adm then (select string_agg(r.reason, ' · ') from public.chat_reports r where r.message_id = m.id and r.handled_at is null) end
    ) as j
    from public.chat_messages m where m.thread_id = t.id order by m.created_at desc limit 100
  ) x;
  if adm then
    select coalesce(nullif(btrim(b.full_name), ''), 'Sans nom') || case when t.seller_id is null then '' else ' ↔ ' || coalesce((select nullif(btrim(s.full_name), '') from public.profiles s where s.id = t.seller_id), 'Sans nom') end into who
      from public.profiles b where b.id = t.buyer_id;
  end if;
  insert into public.chat_reads(thread_id, user_id, last_read_at) values (t.id, uid, clock_timestamp())
  on conflict (thread_id, user_id) do update set last_read_at = excluded.last_read_at;
  update public.notifications set read_at = now() where user_id = uid and read_at is null and title = 'Nouveau message' and body like '%Réf. ' || left(t.id::text, 8) || '.';
  return jsonb_build_object('id', t.id, 'kind', t.kind, 'title', t.title, 'closed', t.closed,
    'can_post', adm or (not t.closed and not (t.kind = 'tender' and exists (select 1 from public.tender_responses where id = t.ref_id and status = 'rejected'))),
    'moderator', adm, 'role', me, 'who', who, 'messages', msgs);
end $$;

create or replace function public.chat_list() returns table (
  id uuid, kind text, title text, closed boolean, last_message_at timestamptz, last_body text, unread int, who text, reports int)
language plpgsql stable security definer set search_path to 'public' as $$
#variable_conflict use_column
declare uid uuid := auth.uid(); adm boolean;
begin
  if uid is null then return; end if;
  adm := public.is_admin();
  return query
  select t.id, t.kind, t.title, t.closed, t.last_message_at,
    (select case when m.hidden and not adm then 'Message retiré' when m.body is null then 'Photo' else left(m.body, 80) end
       from public.chat_messages m where m.thread_id = t.id order by m.created_at desc limit 1),
    (select count(*)::int from public.chat_messages m where m.thread_id = t.id and m.author_id <> uid
       and m.created_at > coalesce((select r.last_read_at from public.chat_reads r where r.thread_id = t.id and r.user_id = uid), '-infinity'::timestamptz)),
    case when adm then (select coalesce(nullif(btrim(b.full_name), ''), 'Sans nom') || case when t.seller_id is null then '' else ' ↔ ' || coalesce((select nullif(btrim(s.full_name), '') from public.profiles s where s.id = t.seller_id), 'Sans nom') end from public.profiles b where b.id = t.buyer_id) end,
    case when adm then (select count(*)::int from public.chat_reports r join public.chat_messages m on m.id = r.message_id where m.thread_id = t.id and r.handled_at is null) else 0 end
  from public.chat_threads t
  where t.last_message_at is not null and public._chat_role(t) is not null
  order by t.last_message_at desc
  limit 100;
end $$;

create or replace function public.chat_unread_count() returns int
language sql stable security definer set search_path to 'public' as $$
  select coalesce(sum(unread), 0)::int from public.chat_list();
$$;

create or replace function public.chat_report(p_message uuid, p_reason text) returns void
language plpgsql security definer set search_path to 'public' as $$
declare uid uuid := auth.uid(); m public.chat_messages; t public.chat_threads; v_reason text := left(btrim(coalesce(p_reason, '')), 300); n int;
begin
  select * into m from public.chat_messages where id = p_message;
  if m.id is not null then select * into t from public.chat_threads where id = m.thread_id; end if;
  if t.id is null or public._chat_role(t) is null then raise exception 'Message inaccessible.'; end if;
  if m.author_id = uid then raise exception 'C''est votre message.'; end if;
  if char_length(v_reason) < 3 then raise exception 'Expliquez en quelques mots ce qui ne va pas.'; end if;
  insert into public.chat_reports(message_id, reporter_id, reason) values (m.id, uid, v_reason) on conflict (message_id, reporter_id) do nothing;
  get diagnostics n = row_count;
  if n > 0 then
    insert into public.notifications(user_id, title, body, type)
    select p.id, 'Message signalé', 'Conversation « ' || t.title || ' ». Réf. ' || left(t.id::text, 8) || '.', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> uid;
  end if;
end $$;

-- Modération : retirer ou rétablir un message, fermer ou rouvrir une conversation. Tracée dans le journal d'audit.
create or replace function public.chat_moderate(p_message uuid, p_hidden boolean) returns void
language plpgsql security definer set search_path to 'public' as $$
begin
  if not public.is_admin() then raise exception 'Réservé à DulyAgrivia.'; end if;
  update public.chat_messages set hidden = coalesce(p_hidden, true) where id = p_message;
  if not found then raise exception 'Message introuvable.'; end if;
  update public.chat_reports set handled_at = now() where message_id = p_message and handled_at is null;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (auth.uid(), case when coalesce(p_hidden, true) then 'chat_message_hidden' else 'chat_message_restored' end, 'chat_messages', p_message, '{}'::jsonb);
end $$;

create or replace function public.chat_close(p_thread uuid, p_closed boolean) returns void
language plpgsql security definer set search_path to 'public' as $$
begin
  if not public.is_admin() then raise exception 'Réservé à DulyAgrivia.'; end if;
  update public.chat_threads set closed = coalesce(p_closed, true) where id = p_thread;
  if not found then raise exception 'Conversation introuvable.'; end if;
  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (auth.uid(), case when coalesce(p_closed, true) then 'chat_closed' else 'chat_reopened' end, 'chat_threads', p_thread, '{}'::jsonb);
end $$;

revoke all on function public.chat_open(text, uuid), public.chat_send(uuid, text, text), public.chat_thread(uuid), public.chat_list(),
  public.chat_unread_count(), public.chat_report(uuid, text), public.chat_moderate(uuid, boolean), public.chat_close(uuid, boolean) from public, anon;
grant execute on function public.chat_open(text, uuid), public.chat_send(uuid, text, text), public.chat_thread(uuid), public.chat_list(),
  public.chat_unread_count(), public.chat_report(uuid, text), public.chat_moderate(uuid, boolean), public.chat_close(uuid, boolean) to authenticated;

-- Photos : dépôt PRIVÉ, JPEG de 3 Mo au plus, affiché par lien signé.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-photos', 'chat-photos', false, 3145728, array['image/jpeg'])
on conflict (id) do nothing;

create or replace function public.chat_photo_visible(p_name text) returns boolean
language sql stable security definer set search_path to 'public' as $$
  select exists (select 1 from public.chat_messages m join public.chat_threads t on t.id = m.thread_id
    where m.photo_path = p_name and not m.hidden and public._chat_role(t) is not null);
$$;
revoke all on function public.chat_photo_visible(text) from public, anon;
grant execute on function public.chat_photo_visible(text) to authenticated;

-- Une photo jointe à un message ne peut plus être supprimée par son auteur (même si le message est retiré).
create or replace function public.chat_photo_used(p_name text) returns boolean
language sql stable security definer set search_path to 'public' as $$
  select (storage.foldername(p_name))[1] = auth.uid()::text and exists (select 1 from public.chat_messages where photo_path = p_name);
$$;
revoke all on function public.chat_photo_used(text) from public, anon;
grant execute on function public.chat_photo_used(text) to authenticated;

do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'chat_photos_insert') then
    create policy chat_photos_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'chat-photos' and (storage.foldername(name))[1] = auth.uid()::text
        and not exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('ouvrier','worker')));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'chat_photos_select') then
    create policy chat_photos_select on storage.objects for select to authenticated
      using (bucket_id = 'chat-photos' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin() or public.chat_photo_visible(name)));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'chat_photos_delete') then
    create policy chat_photos_delete on storage.objects for delete to authenticated
      using (bucket_id = 'chat-photos' and (storage.foldername(name))[1] = auth.uid()::text and not public.chat_photo_used(name));
  end if;
end $$;
