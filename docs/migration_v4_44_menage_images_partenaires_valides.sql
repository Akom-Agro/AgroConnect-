-- V4-44 (lot 119). Additif.
-- 1) Images de l'application : sans droit de lecture sur le dépôt, « Rétablir » ne supprimait pas le fichier.
-- 2) Boutique : liste des partenaires validés, pour ne plus afficher les produits d'un partenaire refusé
--    ou suspendu (le serveur refusait déjà la commande).
do $m$
begin
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='app_images_obj_select') then
    create policy app_images_obj_select on storage.objects
      for select to authenticated using (bucket_id = 'app-images' and public.is_admin());
  end if;
end $m$;

create or replace function public.shop_valid_partners()
returns setof uuid language sql stable security definer set search_path = public
as $f$ select user_id from public.shop_partners where status = 'valide' $f$;

revoke all on function public.shop_valid_partners() from public;
grant execute on function public.shop_valid_partners() to anon, authenticated;
