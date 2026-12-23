-- Lot 121 / V4-46 : le ménage des photos d'annonce du marché ne supprimait rien.
-- Supabase exige le droit de LECTURE en plus du droit de suppression ; il manquait sur le dépôt market-images.
-- Lecture limitée à son propre dossier (ou à l'administrateur). L'affichage public des photos ne change pas.
do $migration$
begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'market_images_owner_select') then
    create policy market_images_owner_select on storage.objects for select to authenticated
      using (bucket_id = 'market-images' and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text));
  end if;
end
$migration$;
