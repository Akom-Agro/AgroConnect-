-- Lot duly-135 / V4-53 (23/12/2026) : rappel le matin même de la tâche (accord du promoteur, 19:15).
-- Additif et rejouable. Si la tâche du jour n'a pas d'ouvrier actif, c'est l'exploitant qui est prévenu :
-- sinon le rappel ne toucherait personne.
create or replace function public.daily_task_reminders()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare
  r record;
  today date := (now() at time zone 'Africa/Douala')::date;
  sent integer := 0;
begin
  for r in
    select t.id, t.due_date, t.field_id, t.assigned_to, left(t.title, 120) as title, f.owner_id,
           exists (select 1 from public.workers w join auth.users u on u.id = w.user_id
                    where w.farm_id = t.farm_id and w.user_id = t.assigned_to
                      and (u.banned_until is null or u.banned_until <= now())) as ready
      from public.tasks t
      join public.farms f on f.id = t.farm_id
     where t.status in ('pending', 'in_progress') and t.due_date = today
  loop
    if r.ready then
      if public.push_alert(r.assigned_to, 'today:' || r.id || ':' || r.due_date,
           'Tâche à faire aujourd’hui',
           r.title || '. À terminer avant la fin de la journée. Réf. ' || left(r.id::text, 8) || '.',
           'warning') then sent := sent + 1; end if;
    else
      if public.push_alert(r.owner_id, 'today-nobody:' || r.id || ':' || r.due_date,
           'Tâche du jour sans ouvrier',
           r.title || '. Prévue aujourd’hui : aucun ouvrier actif ne l’a reçue.'
             || case when r.field_id is not null then ' Réf. ' || left(r.field_id::text, 8) || '.' else '' end,
           'warning') then sent := sent + 1; end if;
    end if;
  end loop;
  return sent;
end $$;
revoke all on function public.daily_task_reminders() from public, anon, authenticated;

-- 05:00 UTC = 06:00 à Douala.
select cron.schedule('daily-task-reminders', '0 5 * * *', 'select public.daily_task_reminders()');
