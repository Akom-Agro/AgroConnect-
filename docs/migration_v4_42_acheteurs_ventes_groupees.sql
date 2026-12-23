-- V4-42 (lot 116) : les acheteurs (et les entreprises) voient les ventes groupées VALIDÉES, les seules achetables.
-- Avant : la lecture était limitée aux offres « ouvert » (ou aux siennes) : une offre validée était invisible à l'acheteur.
-- Lecture seule, additive et idempotente. Ouvriers et visiteurs non connectés : inchangé.
do $migration$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cooperative_offers' and policyname = 'coop_select_validee') then
    create policy coop_select_validee on public.cooperative_offers for select to authenticated
      using (status = 'validé' and exists (select 1 from public.profiles pr where pr.id = auth.uid() and pr.role in ('producteur', 'acheteur')));
  end if;
end
$migration$;
