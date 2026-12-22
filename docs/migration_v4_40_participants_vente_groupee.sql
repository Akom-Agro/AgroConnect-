-- Lot 113 / V4-40 (22/12/2026) : l'organisateur voit QUI s'est engagé sur son offre (avant de la valider).
-- Réservé à l'organisateur de l'offre et aux administrateurs. Aucun téléphone ni e-mail n'est renvoyé.
create or replace function public.coop_offer_participants(p_offer uuid)
returns table(commitment_id uuid, farm_name text, producer_name text, volume_kg numeric)
language sql stable security definer set search_path = public as $f$
  select c.id, f.name, coalesce(p.full_name, 'Sans nom'), c.volume_kg
  from public.commitments c
  join public.farms f on f.id = c.farm_id
  left join public.profiles p on p.id = f.owner_id
  where c.offer_id = p_offer and c.status = 'actif'
    and (public.is_admin() or exists (select 1 from public.cooperative_offers o join public.farms of on of.id = o.farm_id where o.id = p_offer and of.owner_id = auth.uid()))
  order by c.created_at;
$f$;
revoke execute on function public.coop_offer_participants(uuid) from public, anon;
grant execute on function public.coop_offer_participants(uuid) to authenticated;
