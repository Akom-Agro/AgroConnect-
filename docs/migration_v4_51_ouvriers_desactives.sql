-- V4-51 (lot duly-132) : l'exploitant sait quels ouvriers de SON exploitation ont un compte désactivé ;
-- l'ouvrier est prévenu quand une tâche annulée lui est remise. Idempotent.
create or replace function public.farm_disabled_workers(p_farm uuid)
returns table(user_id uuid)
language sql stable security definer set search_path = public, pg_temp as $$
  select w.user_id from public.workers w join auth.users u on u.id = w.user_id
   where w.farm_id = p_farm and u.banned_until > now()
     and (public.is_admin() or exists (select 1 from public.farms f where f.id = p_farm and f.owner_id = auth.uid()))
$$;
revoke all on function public.farm_disabled_workers(uuid) from public, anon;
grant execute on function public.farm_disabled_workers(uuid) to authenticated;

create or replace function public.notify_task_change() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare actor uuid := auth.uid(); owner uuid; title text := left(new.title, 120);
  due text := coalesce(' Échéance ' || to_char(new.due_date, 'DD/MM/YYYY') || '.', '');
  hour text := to_char(now() at time zone 'Africa/Douala', 'YYYY-MM-DD HH24');
  ref text := ' Réf. ' || left(new.id::text, 8) || '.';
begin
  begin
    select f.owner_id into owner from public.farms f where f.id = new.farm_id;
    if new.assigned_to is not null and new.assigned_to is distinct from actor and (tg_op = 'INSERT' or old.assigned_to is distinct from new.assigned_to) then
      if new.status in ('pending', 'in_progress') then
        perform public.push_alert(new.assigned_to, 'task-new:' || new.id || ':' || new.assigned_to, 'Nouvelle tâche', title || '.' || due || ref, 'system');
      end if;
    elsif tg_op = 'UPDATE' and new.assigned_to is not null and new.assigned_to is distinct from actor then
      if new.status = 'cancelled' and old.status <> 'cancelled' then
        perform public.push_alert(new.assigned_to, 'task-cancel:' || new.id || ':' || hour, 'Tâche annulée', title || '.' || ref, 'warning');
      elsif new.status in ('pending', 'in_progress') and (old.status in ('completed', 'cancelled') or (new.title, new.description, new.due_date, new.priority, new.items) is distinct from (old.title, old.description, old.due_date, old.priority, old.items)) then
        perform public.push_alert(new.assigned_to, 'task-edit:' || new.id || ':' || hour, 'Tâche modifiée', title || '.' || due || ref, 'system');
      end if;
    end if;
    if tg_op = 'UPDATE' and new.status = 'completed' and old.status <> 'completed' and owner is distinct from actor then
      perform public.push_alert(owner, 'task-done:' || new.id || ':' || hour, 'Tâche terminée à vérifier',
        title || '.' || case when new.field_id is not null then ' Réf. ' || left(new.field_id::text, 8) || '.' else '' end, 'system');
    end if;
  exception when others then raise warning 'notify_task_change: %', sqlerrm;
  end;
  return new;
end $$;
