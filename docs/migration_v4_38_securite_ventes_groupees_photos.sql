-- Lot 113 / V4-38 (22/12/2026) : sécurité des ventes groupées et des photos vérifiées. Idempotent.
-- FAILLE 1 (grave) : tout producteur pouvait s'engager sur une vente groupée déjà validée et capter
--   la quasi-totalité du partage des commandes suivantes.
-- FAILLE 2 : un vendeur pouvait ajouter ou remplacer des photos après le contrôle.
-- Les administrateurs et les fonctions serveur (auth.uid() nul) ne sont pas concernés.

-- 1) Engagements : modifiables seulement tant que l'offre est « ouvert ».
create or replace function public.guard_commitment()
returns trigger language plpgsql security definer set search_path = public as $f$
declare st text; fo uuid; org uuid;
begin
  if auth.uid() is null or public.is_admin() then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  if tg_op = 'DELETE' then
    select o.status, f.owner_id into st, org
      from public.cooperative_offers o left join public.farms f on f.id = o.farm_id
     where o.id = old.offer_id;
    if st is null then return old; end if; -- offre supprimée (suppression en cascade)
    select owner_id into fo from public.farms where id = old.farm_id;
    if fo is null then return old; end if; -- exploitation supprimée (suppression en cascade)
    if st <> 'ouvert' then raise exception 'Les engagements sont figés après la validation de l''offre'; end if;
    if fo <> auth.uid() and org is distinct from auth.uid() then
      raise exception 'Seuls le producteur concerné ou l''organisateur peuvent retirer cet engagement';
    end if;
    return old;
  end if;

  if tg_op = 'UPDATE' and (new.offer_id <> old.offer_id or new.farm_id <> old.farm_id) then
    raise exception 'Un engagement ne peut pas changer d''offre ou d''exploitation';
  end if;
  -- « for share » : empêche une validation de l'offre au même instant
  select status into st from public.cooperative_offers where id = new.offer_id for share;
  if st is distinct from 'ouvert' then
    raise exception 'Les engagements sont figés après la validation de l''offre';
  end if;
  if new.volume_kg is null or new.volume_kg <= 0 or new.volume_kg > 10000000 then
    raise exception 'Volume engagé invalide';
  end if;
  return new;
end $f$;
revoke execute on function public.guard_commitment() from public, anon, authenticated;
create or replace trigger a_guard_commitment before insert or update or delete on public.commitments
  for each row execute function public.guard_commitment();

-- 2) Offres groupées : commencent « ouvert » ; une fois validées, plus de retour en arrière ni de changement.
create or replace function public.guard_cooperative_offer()
returns trigger language plpgsql security definer set search_path = public as $f$
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then
    if new.status is distinct from 'ouvert' then raise exception 'Une offre groupée commence au statut ouvert'; end if;
    return new;
  end if;
  if new.farm_id <> old.farm_id then raise exception 'L''exploitation organisatrice ne peut pas changer'; end if;
  if new.status is distinct from old.status and not (
       (old.status = 'ouvert' and new.status in ('validé','annulé')) or (old.status = 'validé' and new.status = 'annulé')) then
    raise exception 'Changement de statut non autorisé pour cette offre';
  end if;
  if old.status <> 'ouvert' and (new.price_per_kg is distinct from old.price_per_kg
       or new.target_volume_kg is distinct from old.target_volume_kg or new.crop_id is distinct from old.crop_id
       or new.livestock_type_id is distinct from old.livestock_type_id or new.harvest_date is distinct from old.harvest_date
       or new.payment_terms is distinct from old.payment_terms or new.description is distinct from old.description) then
    raise exception 'Une offre validée ou annulée n''est plus modifiable';
  end if;
  return new;
end $f$;
revoke execute on function public.guard_cooperative_offer() from public, anon, authenticated;
create or replace trigger a_guard_cooperative_offer before insert or update on public.cooperative_offers
  for each row execute function public.guard_cooperative_offer();

-- 3) Photos des offres du marché : figées après l'envoi au contrôle (même règle que l'écran).
create or replace function public.guard_listing_image()
returns trigger language plpgsql security definer set search_path = public as $f$
declare st text; lid uuid;
begin
  if auth.uid() is null or public.is_admin() then
    return case when tg_op = 'DELETE' then old else new end;
  end if;
  if tg_op = 'UPDATE' and new.listing_id <> old.listing_id then
    raise exception 'Une photo ne peut pas changer d''offre';
  end if;
  lid := case when tg_op = 'DELETE' then old.listing_id else new.listing_id end;
  select moderation_status into st from public.market_listings where id = lid for share;
  if st is null then
    return case when tg_op = 'DELETE' then old else new end; -- offre supprimée (cascade)
  end if;
  if st not in ('brouillon','modification_demandee') then
    raise exception 'Les photos ne peuvent plus être changées après l''envoi au contrôle';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $f$;
revoke execute on function public.guard_listing_image() from public, anon, authenticated;
create or replace trigger a_guard_listing_image before insert or update or delete on public.market_listing_images
  for each row execute function public.guard_listing_image();

-- 4) Fichiers (PRÉCAUTION) : aujourd'hui aucune règle de lecture ne couvre « market-images », donc un
--    utilisateur ne peut supprimer aucun de ces fichiers par l'API (vérifié le 22/12). Si une telle règle
--    était ajoutée un jour, les photos contrôlées ou en contrôle resteraient protégées.
alter policy market_images_delete on storage.objects using (
  bucket_id = 'market-images' and (
    public.is_admin() or (
      (storage.foldername(name))[1] = (auth.uid())::text
      and not exists (select 1 from public.market_listing_images i join public.market_listings l on l.id = i.listing_id
                       where i.path = objects.name and l.moderation_status not in ('brouillon','modification_demandee'))
      and not exists (select 1 from public.shop_products p
                       where p.partner_id = auth.uid() and objects.name = any (p.photos) and p.status in ('soumis','publie','suspendu'))
    )
  )
);
