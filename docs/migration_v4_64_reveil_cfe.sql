-- V4-64 (lot 146) : réveil du CFE toutes les 3 heures, avec alerte dans la cloche du super administrateur s'il ne répond plus.
-- Projet AgroConnect. Additive, idempotente. Fonction « reveil » déployée sur les deux projets (sans clé, sans donnée).
create table if not exists public.cfe_reveil (
  id int primary key default 1 check (id = 1),
  request_id bigint,
  asked_at timestamptz
);
alter table public.cfe_reveil enable row level security;
revoke all on public.cfe_reveil from anon, authenticated;

create or replace function public.cfe_reveiller() returns void
language plpgsql security definer set search_path = '' as $$
declare r public.cfe_reveil; code int; boss uuid;
begin
  select * into r from public.cfe_reveil where id = 1 for update;
  -- Résultat de l'appel précédent (pg_net garde les réponses 6 heures).
  if r.request_id is not null and r.asked_at > now() - interval '6 hours' then
    select h.status_code into code from net._http_response h where h.id = r.request_id;
    if code is distinct from 200 then
      for boss in select p.id from public.profiles p where p.role = 'super_admin' loop
        insert into public.alert_log(user_id, key) values (boss, 'cfe_reveil:' || to_char(now(), 'YYYY-MM-DD')) on conflict do nothing;
        if found then
          insert into public.notifications(user_id, title, body, type)
          values (boss, 'Le CFE ne répond pas', 'Le moteur financier n’a pas répondu au dernier contrôle. Vérifiez dans Supabase qu’il n’est pas en pause.', 'cfe');
        end if;
      end loop;
    end if;
  end if;
  insert into public.cfe_reveil(id, request_id, asked_at)
  values (1, net.http_get(url := 'https://anpqemhipazuljpsayrn.supabase.co/functions/v1/reveil', timeout_milliseconds := 20000), now())
  on conflict (id) do update set request_id = excluded.request_id, asked_at = excluded.asked_at;
end $$;
revoke execute on function public.cfe_reveiller() from public, anon, authenticated;

select cron.schedule('cfe-reveil', '23 */3 * * *', $job$select public.cfe_reveiller()$job$);
