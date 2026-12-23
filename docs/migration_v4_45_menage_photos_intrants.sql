-- V4-45 : sans droit de lecture, storage.remove() ne supprime rien (sans erreur).
-- L'administrateur doit pouvoir retirer une photo d'intrant. Lecture publique du dépôt inchangée.
do $$
begin
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='product_labels_admin_select') then
    create policy product_labels_admin_select on storage.objects for select to authenticated
      using (bucket_id = 'product-labels' and public.is_admin());
  end if;
end $$;
