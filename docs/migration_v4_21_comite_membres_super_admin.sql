-- Lot 71 / V4-21 : seul le super administrateur écrit dans committee_members ; plafond de 15 membres en base.
drop policy if exists committee_members_admin_write on public.committee_members;
create policy committee_members_super_admin_write on public.committee_members
  for all to authenticated
  using (public.is_super_admin())
  with check (public.is_super_admin());
create or replace function public.committee_members_cap() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.committee_members) >= 15 then
    raise exception 'Le comité compte déjà 15 membres (maximum).';
  end if;
  return new;
end $$;
revoke execute on function public.committee_members_cap() from public, anon, authenticated;
drop trigger if exists trg_committee_members_cap on public.committee_members;
create trigger trg_committee_members_cap before insert on public.committee_members
  for each row execute function public.committee_members_cap();
