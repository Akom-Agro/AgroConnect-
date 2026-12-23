-- V4-43 (23/12/2026) : les visiteurs sans compte voient les ventes groupees « a vendre » (statut valide).
-- Les offres de test (description commencant par [TEST]) et de demonstration restent cachees aux visiteurs.
-- Lecture seule : commander exige toujours un compte.

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cooperative_offers' and policyname = 'coop_public_read_validee') then
    create policy coop_public_read_validee on public.cooperative_offers
      for select to anon
      using (status = 'validé' and not coalesce(is_demo, false) and coalesce(description, '') not like '[TEST]%');
  end if;
end $$;

-- Kilos encore disponibles (total seulement, aucun nom de producteur ni d'acheteur).
create or replace function public.coop_available_public()
returns table(offer_id uuid, kg_left numeric)
language sql stable security definer set search_path to 'public'
as $f$
  select o.id, public._coop_kg_left(o.id)
  from public.cooperative_offers o
  where o.status = 'validé' and coalesce(o.price_per_kg, 0) > 0
    and not coalesce(o.is_demo, false) and coalesce(o.description, '') not like '[TEST]%';
$f$;
revoke all on function public.coop_available_public() from public;
grant execute on function public.coop_available_public() to anon, authenticated;
