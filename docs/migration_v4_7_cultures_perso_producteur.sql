-- DulyAgrivia — lot duly-36 (18/12/2026) : seuls les producteurs (et admins) peuvent créer une culture personnalisée.
-- Constat des tests de droits : un ouvrier ou un acheteur pouvait insérer une culture « personnalisée »
-- (visible de tous les producteurs, non modérée) et déclencher une demande de fiche.
-- Additif : la règle est recréée avec une condition de rôle en plus.
drop policy if exists crops_insert_custom on public.crops;
create policy crops_insert_custom on public.crops
  for insert to authenticated
  with check (
    is_custom = true and created_by = auth.uid() and active = true
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('producteur','admin','super_admin'))
  );
