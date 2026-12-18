-- LOT 43 — « Images de l'application » : le promoteur choisit quelle PHOTO remplace quelle illustration.
-- Lecture publique (la vitrine affiche les photos aux visiteurs) ; écriture réservée aux administrateurs.
-- Additif : aucune table existante modifiée.

create table if not exists public.app_images (
  slot_key     text primary key check (slot_key ~ '^(group|crop):[a-z0-9 _-]{1,60}$'),
  storage_path text not null check (length(storage_path) between 5 and 200 and storage_path !~ '\.\.'),
  updated_by   uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at   timestamptz not null default now()
);
comment on table public.app_images is 'Photo choisie par l''administrateur pour un emplacement (group:<famille d''illustration> ou crop:<nom de culture normalisé>).';

alter table public.app_images enable row level security;

create policy app_images_select on public.app_images
  for select to anon, authenticated using (true);
create policy app_images_insert on public.app_images
  for insert to authenticated with check (public.is_admin());
create policy app_images_update on public.app_images
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy app_images_delete on public.app_images
  for delete to authenticated using (public.is_admin());

-- Dépôt public en lecture, 3 Mo max, images seulement.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('app-images','app-images', true, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true, file_size_limit=3145728, allowed_mime_types=array['image/jpeg','image/png','image/webp'];

create policy app_images_obj_insert on storage.objects
  for insert to authenticated with check (bucket_id='app-images' and public.is_admin());
create policy app_images_obj_update on storage.objects
  for update to authenticated using (bucket_id='app-images' and public.is_admin()) with check (bucket_id='app-images' and public.is_admin());
create policy app_images_obj_delete on storage.objects
  for delete to authenticated using (bucket_id='app-images' and public.is_admin());
