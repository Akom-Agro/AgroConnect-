-- DulyAgrivia V4-54 : tâches répétées réellement créées, heure de début, notifications du téléphone.
-- Additif. Aucune donnée existante modifiée.

alter table public.tasks add column if not exists series_id uuid;
alter table public.tasks add column if not exists started_at timestamptz;
create unique index if not exists tasks_series_day on public.tasks(farm_id, series_id, due_date) where series_id is not null;
do $c$ begin
  if not exists (select 1 from pg_constraint where conname = 'tasks_recurrence_needs_date') then
    alter table public.tasks add constraint tasks_recurrence_needs_date
      check (recurrence_days is null or (due_date is not null and recurrence_days between 1 and 365)) not valid;
  end if;
end $c$;

-- series_id et started_at sont posés par le serveur, jamais par le navigateur.
create or replace function public.task_server_fields() returns trigger language plpgsql set search_path = public as $f$
begin
  if auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    new.series_id := null; new.started_at := null;
    return new;
  end if;
  new.series_id := old.series_id;
  if new.status = 'in_progress' and old.status is distinct from 'in_progress' then new.started_at := now();
  else new.started_at := old.started_at; end if;
  return new;
end $f$;
revoke all on function public.task_server_fields() from public, anon, authenticated;
create or replace trigger z_task_server_fields before insert or update on public.tasks
  for each row execute function public.task_server_fields();

-- Crée la tâche suivante de chaque série quand son jour arrive (même si la précédente n'est pas faite).
-- La série s'arrête si la dernière tâche est annulée ou si la répétition est retirée.
create or replace function public.spawn_recurring_tasks()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare
  r record;
  today date := (now() at time zone 'Africa/Douala')::date;
  nxt date;
  made integer := 0;
begin
  for r in
    select distinct on (t.farm_id, coalesce(t.series_id, t.id)) t.*, coalesce(t.series_id, t.id) as root
      from public.tasks t
     where t.due_date is not null and (t.recurrence_days is not null or t.series_id is not null)
     order by t.farm_id, coalesce(t.series_id, t.id), t.due_date desc, t.created_at desc
  loop
    if r.status = 'cancelled' or r.recurrence_days is null or r.recurrence_days < 1
       or r.due_date + r.recurrence_days > today then continue; end if;
    nxt := r.due_date + r.recurrence_days;
    while nxt + r.recurrence_days <= today loop nxt := nxt + r.recurrence_days; end loop;
    begin
      insert into public.tasks(farm_id, field_id, herd_id, assigned_to, assigned_invite, title, description,
                               priority, due_date, work_type_id, product_id, recurrence_days, items, series_id)
      values (r.farm_id, r.field_id, r.herd_id,
        case when exists (select 1 from public.workers w where w.farm_id = r.farm_id and w.user_id = r.assigned_to)
             then r.assigned_to end,
        r.assigned_invite, r.title, r.description, r.priority, nxt, r.work_type_id, r.product_id,
        r.recurrence_days, r.items, r.root)
      on conflict do nothing;
      if found then made := made + 1; end if;
    exception when others then
      raise warning 'spawn_recurring_tasks %: %', r.id, sqlerrm;
    end;
  end loop;
  return made;
end $$;
revoke all on function public.spawn_recurring_tasks() from public, anon, authenticated;

-- Notifications du téléphone. Les clés sont créées par la fonction serveur ; aucun droit côté navigateur.
create table if not exists public.push_config (
  id smallint primary key default 1 check (id = 1),
  public_key text, private_key text,
  auto_token text not null default encode(extensions.gen_random_bytes(32), 'hex')
);
alter table public.push_config enable row level security;
revoke all on public.push_config from public, anon, authenticated;
insert into public.push_config(id) values (1) on conflict do nothing;

create table if not exists public.push_subscriptions (
  endpoint text primary key check (char_length(endpoint) <= 1000
    and endpoint ~ '^https://(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)/'),
  user_id uuid not null references public.profiles(id) on delete cascade,
  p256dh text not null check (char_length(p256dh) between 20 and 200),
  auth text not null check (char_length(auth) between 8 and 100),
  created_at timestamptz not null default now()
);
create index if not exists push_subscriptions_user on public.push_subscriptions(user_id);
alter table public.push_subscriptions enable row level security;
revoke all on public.push_subscriptions from public, anon, authenticated;

create or replace function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
returns void language plpgsql security definer set search_path to 'public' as $$
begin
  if auth.uid() is null then raise exception 'Connexion requise.'; end if;
  delete from public.push_subscriptions where endpoint = p_endpoint;
  delete from public.push_subscriptions where endpoint in (
    select endpoint from public.push_subscriptions where user_id = auth.uid() order by created_at desc offset 4);
  insert into public.push_subscriptions(endpoint, user_id, p256dh, auth) values (p_endpoint, auth.uid(), p_p256dh, p_auth);
end $$;
revoke all on function public.save_push_subscription(text, text, text) from public, anon, authenticated;
grant execute on function public.save_push_subscription(text, text, text) to authenticated;

create or replace function public.delete_push_subscription(p_endpoint text)
returns void language sql security definer set search_path to 'public' as $$
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
$$;
revoke all on function public.delete_push_subscription(text) from public, anon, authenticated;
grant execute on function public.delete_push_subscription(text) to authenticated;

-- Qui doit être rappelé maintenant (lu uniquement par la fonction serveur).
create or replace function public.push_targets()
returns table(endpoint text, p256dh text, auth text, nb integer, first_title text)
language sql security definer set search_path to 'public' as $$
  select s.endpoint, s.p256dh, s.auth, count(*)::integer,
         (array_agg(left(t.title, 120) order by t.due_date, t.created_at))[1]
    from public.tasks t
    join public.workers w on w.farm_id = t.farm_id and w.user_id = t.assigned_to
    join auth.users u on u.id = t.assigned_to and (u.banned_until is null or u.banned_until <= now())
    join public.push_subscriptions s on s.user_id = t.assigned_to
   where t.due_date <= (now() at time zone 'Africa/Douala')::date
     and (t.status = 'pending'
          or (t.status = 'in_progress' and coalesce(t.started_at, t.created_at) <= now() - interval '1 hour'))
   group by s.endpoint, s.p256dh, s.auth
$$;
revoke all on function public.push_targets() from public, anon, authenticated;
grant execute on function public.push_targets() to service_role;

create or replace function public.task_push_kick()
returns void language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare t text;
begin
  if not exists (select 1 from public.push_targets()) then return; end if;
  select auto_token into t from public.push_config where id = 1;
  perform net.http_post(
    url := 'https://iexwjycgqmwodmuxfjqd.supabase.co/functions/v1/task-push',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-auto-token', t),
    body := '{"action":"send"}'::jsonb,
    timeout_milliseconds := 20000);
exception when others then
  raise warning 'task_push_kick: %', sqlerrm;
end $$;
revoke all on function public.task_push_kick() from public, anon, authenticated;

-- 06 h (Douala) : tâches répétées puis rappel du matin. Toutes les 30 min de 06 h à 18 h 35 : rappel du téléphone.
select cron.schedule('daily-task-reminders', '0 5 * * *',
  'select public.spawn_recurring_tasks(); select public.daily_task_reminders();');
select cron.schedule('task-push', '5,35 5-17 * * *', 'select public.task_push_kick();');
