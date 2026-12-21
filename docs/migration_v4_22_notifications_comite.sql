-- Lot 76 / V4-22 : notifications du comité technique (candidature déposée, décision du vote).
-- Additif : un déclencheur sur committee_candidates écrit dans la table notifications existante.
-- Un échec de notification ne bloque JAMAIS la candidature ni la clôture (simple avertissement serveur).
-- Le candidat ne reçoit que le résultat (jamais les votes ni les commentaires).

create or replace function public.committee_notify_candidacy()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  begin
    if tg_op = 'INSERT' then
      insert into public.notifications(user_id, title, body, type)
      select m.user_id,
             'Nouvelle candidature au comité technique',
             'Un producteur a déposé une candidature (domaine : ' || new.specialty || '). Ouvrez Comité technique → Candidatures pour l''examiner et voter.',
             'committee'
      from public.committee_members m
      where m.user_id is distinct from new.user_id;
    elsif tg_op = 'UPDATE' and old.status = 'en_attente' and new.status in ('accepte', 'refuse') then
      insert into public.notifications(user_id, title, body, type)
      values (
        new.user_id,
        case when new.status = 'accepte' then 'Candidature acceptée' else 'Candidature non retenue' end,
        case when new.status = 'accepte'
             then 'Vous êtes désormais membre du comité technique. Le menu « Comité technique » est disponible dans votre espace.'
             else 'Votre candidature au comité technique n''a pas été retenue cette fois. Vous pourrez en déposer une nouvelle.' end,
        'committee'
      );
    end if;
  exception when others then
    raise warning 'committee_notify_candidacy: %', sqlerrm;
  end;
  return new;
end $$;

revoke all on function public.committee_notify_candidacy() from public, anon, authenticated;

drop trigger if exists trg_committee_notify_candidacy on public.committee_candidates;
create trigger trg_committee_notify_candidacy
  after insert or update of status on public.committee_candidates
  for each row execute function public.committee_notify_candidacy();
