-- Lot duly-131 / V4-50 : alertes du quotidien (cahier des charges §18, maquette écran 25).
-- Additif et rejouable. Les textes sont écrits par le serveur et affichés en texte brut ; chaque message se termine
-- par « Réf. xxxxxxxx. » (8 caractères de l'identifiant) pour ouvrir la bonne page.

-- 1. Journal anti-doublon : aucune lecture ni écriture par les utilisateurs.
create table if not exists public.alert_log (
  user_id uuid not null references public.profiles(id) on delete cascade,
  key text not null check (char_length(key) <= 200),
  created_at timestamptz not null default now(),
  primary key (user_id, key)
);
alter table public.alert_log enable row level security;
revoke all on public.alert_log from anon, authenticated;

create or replace function public.push_alert(p_user uuid, p_key text, p_title text, p_body text, p_type text)
returns boolean language plpgsql security definer set search_path to 'public' as $$
begin
  if p_user is null then return false; end if;
  insert into public.alert_log(user_id, key) values (p_user, left(p_key, 200)) on conflict do nothing;
  if not found then return false; end if;
  insert into public.notifications(user_id, title, body, type) values (p_user, p_title, left(p_body, 500), p_type);
  return true;
end $$;
revoke all on function public.push_alert(uuid, text, text, text, text) from public, anon, authenticated;

-- 2. Nouvel appel d'offres : producteurs qui ont un champ (ou un troupeau) de ce produit.
--    Le texte libre de l'acheteur n'est jamais recopié. Limites anti-abus : une alerte par acheteur, produit et jour,
--    et 5 alertes d'appel d'offres au plus par producteur et par jour.
create or replace function public.notify_tender_producers()
returns trigger language plpgsql security definer set search_path to 'public' as $$
declare
  r record;
  label text;
  elevage boolean := new.crop_id is null;
  day text := to_char(now() at time zone 'Africa/Douala', 'YYYY-MM-DD');
begin
  begin
    if new.status <> 'open' or coalesce(new.is_demo, false) then return new; end if;
    if elevage then
      select left(name, 60) into label from public.livestock_types where id = new.livestock_type_id;
    else
      select left(name, 60) into label from public.crops where id = new.crop_id;
    end if;
    for r in
      select f.owner_id from public.fields fi join public.farms f on f.id = fi.farm_id
       where not elevage and fi.crop_id = new.crop_id and f.owner_id <> new.buyer_id
      union
      select f.owner_id from public.herds h join public.farms f on f.id = h.farm_id
       where elevage and h.livestock_type_id = new.livestock_type_id and f.owner_id <> new.buyer_id
    loop
      if (select count(*) from public.alert_log a where a.user_id = r.owner_id and a.key like 'tender:' || day || ':%') < 5 then
        perform public.push_alert(
          r.owner_id,
          'tender:' || day || ':' || new.buyer_id || ':' || coalesce(new.crop_id, new.livestock_type_id),
          case when elevage then 'Appel d’offres pour votre élevage' else 'Appel d’offres pour vos cultures' end,
          coalesce(label, 'Produit') || ' : ' || replace(to_char(new.volume_kg, 'FM999,999,999,990'), ',', ' ') || ' kg demandés'
            || coalesce(', livraison jusqu’au ' || to_char(new.delivery_to, 'DD/MM/YYYY'), '') || '. Réf. ' || left(new.id::text, 8) || '.',
          'commercial');
      end if;
    end loop;
  exception when others then
    raise warning 'notify_tender_producers: %', sqlerrm;
  end;
  return new;
end $$;
revoke all on function public.notify_tender_producers() from public, anon, authenticated;
drop trigger if exists y_notify_tender_producers on public.tenders;
create trigger y_notify_tender_producers after insert on public.tenders
  for each row execute function public.notify_tender_producers();

-- 3. Tâches : reçue, modifiée, annulée (ouvrier) ; terminée (exploitant).
create or replace function public.notify_task_change()
returns trigger language plpgsql security definer set search_path to 'public' as $$
declare
  actor uuid := auth.uid();
  owner uuid;
  title text := left(new.title, 120);
  due text := coalesce(' Échéance ' || to_char(new.due_date, 'DD/MM/YYYY') || '.', '');
  hour text := to_char(now() at time zone 'Africa/Douala', 'YYYY-MM-DD HH24');
  ref text := ' Réf. ' || left(new.id::text, 8) || '.';
begin
  begin
    select f.owner_id into owner from public.farms f where f.id = new.farm_id;
    if new.assigned_to is not null and new.assigned_to is distinct from actor
       and (tg_op = 'INSERT' or old.assigned_to is distinct from new.assigned_to) then
      if new.status in ('pending', 'in_progress') then
        perform public.push_alert(new.assigned_to, 'task-new:' || new.id || ':' || new.assigned_to,
          'Nouvelle tâche', title || '.' || due || ref, 'system');
      end if;
    elsif tg_op = 'UPDATE' and new.assigned_to is not null and new.assigned_to is distinct from actor then
      if new.status = 'cancelled' and old.status <> 'cancelled' then
        perform public.push_alert(new.assigned_to, 'task-cancel:' || new.id || ':' || hour,
          'Tâche annulée', title || '.' || ref, 'warning');
      elsif new.status in ('pending', 'in_progress') and (old.status = 'completed'
         or (new.title, new.description, new.due_date, new.priority, new.items)
            is distinct from (old.title, old.description, old.due_date, old.priority, old.items)) then
        perform public.push_alert(new.assigned_to, 'task-edit:' || new.id || ':' || hour,
          'Tâche modifiée', title || '.' || due || ref, 'system');
      end if;
    end if;
    if tg_op = 'UPDATE' and new.status = 'completed' and old.status <> 'completed' and owner is distinct from actor then
      perform public.push_alert(owner, 'task-done:' || new.id || ':' || hour,
        'Tâche terminée à vérifier',
        title || '.' || case when new.field_id is not null then ' Réf. ' || left(new.field_id::text, 8) || '.' else '' end, 'system');
    end if;
  exception when others then
    raise warning 'notify_task_change: %', sqlerrm;
  end;
  return new;
end $$;
revoke all on function public.notify_task_change() from public, anon, authenticated;
drop trigger if exists y_notify_task_change on public.tasks;
create trigger y_notify_task_change after insert or update on public.tasks
  for each row execute function public.notify_task_change();

-- 4. Alertes à date : récolte proche, tâche en retard, délai après traitement, travail à refaire, abonnement PRO.
create or replace function public.daily_alerts()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare
  r record;
  today date := (now() at time zone 'Africa/Douala')::date;
  sent integer := 0;
begin
  -- Récolte proche : un rappel à 14 jours ou moins, un autre à 3 jours ou moins.
  for r in
    select h.id, h.estimated_date, fi.id as field_id, left(fi.name, 80) as field_name, f.owner_id
      from public.harvest_forecasts h
      join public.fields fi on fi.id = h.field_id
      join public.farms f on f.id = fi.farm_id
     where h.estimated_date between today and today + 14
  loop
    if public.push_alert(r.owner_id,
         'harvest:' || r.id || ':' || r.estimated_date || case when r.estimated_date - today <= 3 then ':j3' else ':j14' end,
         'Récolte proche',
         r.field_name || ' : récolte prévue vers le ' || to_char(r.estimated_date, 'DD/MM/YYYY') || ' (estimation). Réf. ' || left(r.field_id::text, 8) || '.',
         'system') then sent := sent + 1; end if;
  end loop;

  -- Récolte prévue avant la fin du délai saisi après un traitement.
  for r in
    select t.field_id, max(t.pre_harvest_until) as until, left(fi.name, 80) as field_name, f.owner_id
      from public.treatments t
      join public.fields fi on fi.id = t.field_id
      join public.farms f on f.id = fi.farm_id
     where t.pre_harvest_until > today
     group by t.field_id, fi.name, f.owner_id
  loop
    if exists (select 1 from public.harvest_forecasts h where h.field_id = r.field_id and h.estimated_date between today and r.until - 1) then
      if public.push_alert(r.owner_id, 'phi-wait:' || r.field_id || ':' || r.until,
           'Attendez avant de récolter',
           r.field_name || ' : ne pas récolter avant le ' || to_char(r.until, 'DD/MM/YYYY') || ' (délai après traitement). Réf. ' || left(r.field_id::text, 8) || '.',
           'warning') then sent := sent + 1; end if;
    end if;
  end loop;

  -- Délai terminé (le dernier délai du champ arrive à échéance).
  for r in
    select t.field_id, max(t.pre_harvest_until) as until, left(fi.name, 80) as field_name, f.owner_id
      from public.treatments t
      join public.fields fi on fi.id = t.field_id
      join public.farms f on f.id = fi.farm_id
     where t.pre_harvest_until is not null
     group by t.field_id, fi.name, f.owner_id
    having max(t.pre_harvest_until) between today - 2 and today and bool_or(t.pre_harvest_until > t.treatment_date)
  loop
    if public.push_alert(r.owner_id, 'phi-end:' || r.field_id || ':' || r.until,
         'Délai après traitement terminé',
         r.field_name || ' : le délai saisi avant récolte est terminé depuis le ' || to_char(r.until, 'DD/MM/YYYY') || '. Réf. ' || left(r.field_id::text, 8) || '.',
         'system') then sent := sent + 1; end if;
  end loop;

  -- Travail à refaire (répétition saisie dans le journal), sauf s'il a déjà été refait.
  for r in
    select t.id, t.field_id, t.treatment_date + t.recurrence_days as next_date, left(fi.name, 80) as field_name,
           left(coalesce(w.name, t.type), 80) as work, f.owner_id
      from public.treatments t
      join public.fields fi on fi.id = t.field_id
      join public.farms f on f.id = fi.farm_id
      left join public.work_types w on w.id = t.work_type_id
     where t.recurrence_days is not null
       and t.treatment_date + t.recurrence_days between today - 2 and today + 1
       and not exists (select 1 from public.treatments n where n.field_id = t.field_id and n.id <> t.id
                         and n.type = t.type and n.work_type_id is not distinct from t.work_type_id and n.treatment_date > t.treatment_date)
  loop
    if public.push_alert(r.owner_id, 'redo:' || r.id || ':' || r.next_date,
         'Travail à refaire',
         r.field_name || ' : « ' || r.work || ' » prévu le ' || to_char(r.next_date, 'DD/MM/YYYY') || '. Réf. ' || left(r.field_id::text, 8) || '.',
         'system') then sent := sent + 1; end if;
  end loop;

  -- Tâche en retard (30 jours au plus, pour ne pas ressortir les très anciennes).
  for r in
    select t.id, t.due_date, t.field_id, left(t.title, 120) as title, f.owner_id
      from public.tasks t
      join public.farms f on f.id = t.farm_id
     where t.status in ('pending', 'in_progress') and t.due_date between today - 30 and today - 1
  loop
    if public.push_alert(r.owner_id, 'late:' || r.id || ':' || r.due_date,
         'Tâche en retard',
         r.title || '. Échéance dépassée : ' || to_char(r.due_date, 'DD/MM/YYYY') || '.'
           || case when r.field_id is not null then ' Réf. ' || left(r.field_id::text, 8) || '.' else '' end,
         'warning') then sent := sent + 1; end if;
  end loop;

  -- Abonnement PRO : 7 jours avant, la veille, puis à la fin.
  for r in
    select p.id, p.pro_expires_at,
           case when p.pro_expires_at <= now() then 'j0' when p.pro_expires_at <= now() + interval '1 day' then 'j1' else 'j7' end as stage
      from public.profiles p
     where p.plan = 'pro' and p.pro_expires_at between now() - interval '3 days' and now() + interval '7 days'
  loop
    if public.push_alert(r.id, 'pro:' || (r.pro_expires_at at time zone 'Africa/Douala')::date || ':' || r.stage,
         case when r.stage = 'j0' then 'Abonnement PRO terminé' else 'Abonnement PRO bientôt terminé' end,
         case when r.stage = 'j0' then 'Votre abonnement PRO a pris fin le ' else 'Votre abonnement PRO prend fin le ' end
           || to_char(r.pro_expires_at at time zone 'Africa/Douala', 'DD/MM/YYYY') || '.',
         'warning') then sent := sent + 1; end if;
  end loop;

  return sent;
end $$;
revoke all on function public.daily_alerts() from public, anon, authenticated;

-- 05:00 UTC = 06:00 à Douala.
select cron.schedule('daily-alerts', '0 5 * * *', 'select public.daily_alerts()');

-- 5. Délai avant récolte saisi à la main : cohérent avec la date du travail.
alter table public.treatments drop constraint if exists treatments_pre_harvest_range;
alter table public.treatments add constraint treatments_pre_harvest_range
  check (pre_harvest_until is null or (pre_harvest_until >= treatment_date and pre_harvest_until <= treatment_date + 730)) not valid;

-- 6. Une notification ne peut être que marquée lue par son destinataire (titre et texte non modifiables).
revoke update on public.notifications from anon, authenticated;
grant update (read_at) on public.notifications to authenticated;
