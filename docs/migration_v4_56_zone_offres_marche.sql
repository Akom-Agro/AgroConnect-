-- V4-56 (lot 138) : zone de production des offres du marché (cahier des charges §7 et §14).
-- Saisie par le vendeur (région du Cameroun + ville ou village facultatif). Aucune position GPS.
-- Additif et idempotent. Le gel après soumission est déjà assuré par enforce_market_moderation_transition.
alter table public.market_listings add column if not exists region text;
alter table public.market_listings add column if not exists locality text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'market_listings_region_liste' and conrelid = 'public.market_listings'::regclass) then
    alter table public.market_listings add constraint market_listings_region_liste
      check (region is null or region in ('Adamaoua','Centre','Est','Extrême-Nord','Littoral','Nord','Nord-Ouest','Ouest','Sud','Sud-Ouest','Hors du Cameroun'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'market_listings_locality_longueur' and conrelid = 'public.market_listings'::regclass) then
    alter table public.market_listings add constraint market_listings_locality_longueur
      check (locality is null or char_length(locality) <= 60);
  end if;
end $$;
