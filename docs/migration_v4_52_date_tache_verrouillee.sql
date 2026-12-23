-- V4-52 (23/12/2026) : la date prévue d'une tâche ne se change pas (règle du promoteur) ;
-- l'heure de fin est celle du serveur. Appliquée.
create or replace function public.guard_task_dates() returns trigger language plpgsql set search_path = public as $f$
begin
  if auth.uid() is null then return new; end if;
  if new.due_date is distinct from old.due_date then
    raise exception 'La date prévue d''une tâche ne se change pas.';
  end if;
  if new.status = 'completed' and old.status is distinct from 'completed' then
    new.completed_at := now();
  elsif new.completed_at is distinct from old.completed_at then
    new.completed_at := old.completed_at;
  end if;
  return new;
end $f$;
revoke all on function public.guard_task_dates() from public, anon, authenticated;
create or replace trigger b_guard_task_dates before update on public.tasks for each row execute function public.guard_task_dates();
