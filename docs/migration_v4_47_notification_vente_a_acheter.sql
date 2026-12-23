-- Lot 121 / V4-47 : les acheteurs sont prévenus (cloche) quand une vente groupée est mise en vente.
-- Une offre qui passe au statut « validé », avec un prix et des kilos engagés, est achetable.
-- Aucune donnée personnelle dans le message : culture ou espèce, kilos, prix, numéro court de l'offre.
-- Un acheteur n'est prévenu qu'une fois par offre. Un échec ne bloque JAMAIS la validation.
create or replace function public.notify_coop_offer_on_sale()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  kg numeric;
  item text;
  ref text := left(new.id::text, 8);
  titre text;
begin
  begin
    if old.status is distinct from new.status and new.status = 'validé'
       and not coalesce(new.is_demo, false) and coalesce(new.price_per_kg, 0) > 0 then
      select coalesce(sum(volume_kg), 0) into kg from public.commitments where offer_id = new.id and status = 'actif';
      if kg >= 1 then
        select coalesce((select name from public.crops where id = new.crop_id),
                        (select name from public.livestock_types where id = new.livestock_type_id), 'Produit') into item;
        titre := 'Nouvelle vente groupée à acheter' || case when new.livestock_type_id is not null then ' (élevage)' else '' end;
        insert into public.notifications(user_id, title, body, type)
        select p.id, titre,
               left(item, 60) || ' : ' || replace(to_char(floor(kg), 'FM999,999,999,990'), ',', ' ') || ' kg à '
               || replace(to_char(new.price_per_kg, 'FM999,999,999,990'), ',', ' ') || ' FCFA/kg. Réf. ' || ref || '.',
               'commercial'
        from public.profiles p
        where p.role = 'acheteur'
          and p.id is distinct from (select owner_id from public.farms where id = new.farm_id)
          and not exists (select 1 from public.notifications n where n.user_id = p.id and n.title = titre and n.body like '%Réf. ' || ref || '.');
      end if;
    end if;
  exception when others then
    raise warning 'notify_coop_offer_on_sale: %', sqlerrm;
  end;
  return new;
end $$;

revoke all on function public.notify_coop_offer_on_sale() from public, anon, authenticated;

create or replace trigger y_notify_coop_offer after update of status on public.cooperative_offers
  for each row execute function public.notify_coop_offer_on_sale();
