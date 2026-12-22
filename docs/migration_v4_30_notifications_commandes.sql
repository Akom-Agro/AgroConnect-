-- Lot 99 / V4-30 : notifications de commandes (boutique, marché, ventes groupées).
-- Additif : un déclencheur sur les trois tables de commandes écrit dans la table notifications existante.
-- Un échec de notification ne bloque JAMAIS la commande ni le paiement (simple avertissement serveur).
-- Aucune adresse, aucun téléphone, aucune note de l'acheteur dans les messages.

create or replace function public.notify_order_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  n jsonb := to_jsonb(new);
  buyer uuid := new.buyer_id;
  seller uuid;
  actor uuid := auth.uid();
  label text;
  amount text;
  st_changed boolean := old.status is distinct from new.status;
  po_changed boolean := old.payout_status is distinct from new.payout_status;
begin
  begin
    seller := case when tg_table_name = 'shop_orders' then (n->>'partner_id')::uuid else (n->>'seller_id')::uuid end;
    label := case tg_table_name
               when 'shop_orders' then 'Commande boutique n° '
               when 'market_orders' then 'Commande du marché n° '
               else 'Vente groupée n° ' end || left(new.id::text, 8)
             || coalesce(' (' || left(n->>'product_name', 80) || ')', '');
    amount := replace(to_char(new.gross_amount, 'FM999,999,999,990'), ',', ' ') || ' FCFA';

    if st_changed and new.status = 'paye' then
      insert into public.notifications(user_id, title, body, type) values
        (seller, 'Commande payée : à expédier', label || ' : ' || amount || '. Préparez la livraison.', 'commercial'),
        (buyer, 'Paiement confirmé', label || ' : ' || amount || '. Le vendeur est prévenu.', 'commercial');
      if tg_table_name = 'coop_orders' then
        insert into public.notifications(user_id, title, body, type)
        select s.owner_id, 'Vente groupée : commande payée',
               label || '. Votre part nette prévue : ' || replace(to_char(sum(s.net_share), 'FM999,999,999,990'), ',', ' ') || ' FCFA.', 'commercial'
        from public.coop_order_shares s
        where s.order_id = new.id and s.owner_id <> seller and s.owner_id <> buyer
        group by s.owner_id;
      end if;

    elsif st_changed and new.status = 'expediee' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Commande expédiée', label || ' est en route.', 'commercial');

    elsif st_changed and new.status = 'livree' then
      insert into public.notifications(user_id, title, body, type)
      values (buyer, 'Commande livrée : confirmez la réception', label || '. Vérifiez la marchandise, puis confirmez la réception ou signalez un problème.', 'commercial');

    elsif st_changed and new.status = 'recue' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Réception confirmée', label || '. Le reversement est à effectuer.', 'commercial');
      if old.status = 'litige' then
        insert into public.notifications(user_id, title, body, type)
        values (buyer, 'Litige clos', label || ' : la commande est considérée comme reçue.', 'commercial');
      end if;
      insert into public.notifications(user_id, title, body, type)
      select p.id, 'Reversement à effectuer', label || ' : ' || amount || '.', 'commercial'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;

    elsif st_changed and new.status = 'litige' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Litige signalé', label || '. Ouvrez la commande pour voir le problème. Le reversement est retenu.', 'warning');
      insert into public.notifications(user_id, title, body, type)
      select p.id, 'Litige à traiter', label || ' : ' || amount || '.', 'warning'
      from public.profiles p where p.role = 'super_admin' and p.id <> seller;

    elsif st_changed and new.status = 'annulee' then
      -- L'acheteur n'est prévenu que si l'annulation ne vient pas de lui.
      if actor is distinct from buyer then
        insert into public.notifications(user_id, title, body, type)
        values (buyer, 'Commande annulée', label || ' a été annulée sans paiement enregistré.', 'warning');
      end if;

    elsif st_changed and new.status = 'remboursee' then
      insert into public.notifications(user_id, title, body, type) values
        (buyer, 'Commande marquée remboursée', label || ' : ' || amount || '. Le retour de l''argent est traité séparément par le prestataire de paiement.', 'warning'),
        (seller, 'Commande remboursée', label || '. N''expédiez pas cette commande.', 'warning');
    end if;

    if po_changed and new.payout_status = 'verse' then
      insert into public.notifications(user_id, title, body, type)
      values (seller, 'Reversement enregistré', label || '. Référence : ' || coalesce(left(new.payout_reference, 80), 'non renseignée') || '.', 'commercial');
    end if;
  exception when others then
    raise warning 'notify_order_change: %', sqlerrm;
  end;
  return new;
end $$;

revoke all on function public.notify_order_change() from public, anon, authenticated;

create or replace trigger y_notify_shop_order after update of status, payout_status on public.shop_orders
  for each row execute function public.notify_order_change();
create or replace trigger y_notify_market_order after update of status, payout_status on public.market_orders
  for each row execute function public.notify_order_change();
create or replace trigger y_notify_coop_order after update of status, payout_status on public.coop_orders
  for each row execute function public.notify_order_change();
