-- Lot 52 / V4-18 : ventes avec DEUX modes de paiement en parallèle. Additif.
--   direct     = modèle B : l'acheteur paie le producteur ; DulyAgrivia enregistre la vente et la commission due.
--   plateforme = modèle A : l'acheteur paie sur la plateforme ; livraison / réception avant reversement.
-- Le mode « plateforme » est PRÉPARÉ mais FERMÉ aux vendeurs tant que le paiement réel n'est pas ouvert
-- (payment_gateway_config.live_enabled = false) : seul un administrateur peut le positionner.
alter table public.sales add column if not exists payment_mode text not null default 'direct';
alter table public.sales add column if not exists delivery_status text not null default 'a_livrer';
alter table public.sales add column if not exists commission_status text not null default 'due';
alter table public.sales drop constraint if exists sales_payment_mode_check;
alter table public.sales add constraint sales_payment_mode_check check (payment_mode in ('direct','plateforme'));
alter table public.sales drop constraint if exists sales_delivery_status_check;
alter table public.sales add constraint sales_delivery_status_check check (delivery_status in ('a_livrer','livree','recue','litige'));
alter table public.sales drop constraint if exists sales_commission_status_check;
alter table public.sales add constraint sales_commission_status_check check (commission_status in ('due','payee','retenue'));

drop policy if exists sales_seller_insert on public.sales;
create policy sales_seller_insert on public.sales for insert to authenticated
  with check (
    (seller_id = auth.uid() and (public.is_pro() or public.is_admin())
       and payment_mode = 'direct' and delivery_status = 'a_livrer' and commission_status = 'due' and status = 'en_attente')
    or public.is_admin()
  );
