-- Migration v4_65 — Sécurité des fonctions (relevé du 31/12/2026, projet AgroConnect iexwjycgqmwodmuxfjqd).
-- Additive et réversible (voir le bloc « RETOUR ARRIÈRE » en fin de fichier). Aucune donnée modifiée, aucun secret.
--
-- 1. Six fonctions d'aide des règles RLS ne sont plus appelables sans connexion (rôle anon) :
--    is_committee, is_farm_member, is_farm_owner, is_field_member, is_pro, is_super_admin.
--    Elles ne répondaient que « faux » à un visiteur, mais rien ne justifie de les exposer.
--    is_admin reste ouverte à anon : elle sert dans des règles lues par les visiteurs
--    (help_entries, shop_products) ; la fermer casserait ces pages publiques.
-- 2. Les deux règles qui appellent is_super_admin / is_pro et valaient pour « public »
--    passent à « authenticated » (sinon un visiteur recevrait une erreur au lieu d'un refus normal).
-- 3. compute_commission_rate (taux de commission, y compris par partenaire) n'est plus lisible
--    par n'importe quel compte connecté. Les commandes continuent de l'utiliser (fonctions
--    SECURITY DEFINER du propriétaire postgres). Le simulateur de l'admin passe par une nouvelle
--    fonction admin_compute_commission_rate réservée aux administrateurs.
--    À déployer avec le changement de src/admincommission.tsx (même lot).

begin;

-- 1. Aides RLS : connectés et serveur seulement.
grant execute on function public.is_committee() to authenticated, service_role;
grant execute on function public.is_farm_member(uuid) to authenticated, service_role;
grant execute on function public.is_farm_owner(uuid) to authenticated, service_role;
grant execute on function public.is_field_member(uuid) to authenticated, service_role;
grant execute on function public.is_pro() to authenticated, service_role;
grant execute on function public.is_super_admin() to authenticated, service_role;

revoke execute on function public.is_committee() from public, anon;
revoke execute on function public.is_farm_member(uuid) from public, anon;
revoke execute on function public.is_farm_owner(uuid) from public, anon;
revoke execute on function public.is_field_member(uuid) from public, anon;
revoke execute on function public.is_pro() from public, anon;
revoke execute on function public.is_super_admin() from public, anon;

-- 2. Règles concernées : réservées aux comptes connectés.
alter policy audit_super_admin_read on public.audit_logs to authenticated;
alter policy market_listings_seller_insert on public.market_listings to authenticated;

-- 3. Taux de commission : plus de lecture directe par les comptes connectés.
create or replace function public.admin_compute_commission_rate(
  p_scope text,
  p_category text default null,
  p_partner uuid default null,
  p_amount numeric default 0,
  p_date date default current_date
)
returns table(rate numeric, rule_id uuid)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not coalesce(public.is_admin(), false) then
    raise exception 'Réservé à l''administrateur' using errcode = '42501';
  end if;
  if p_scope is null or char_length(p_scope) > 40 then
    raise exception 'Périmètre invalide' using errcode = '22023';
  end if;
  if p_amount is null or p_amount < 0 or p_amount > 1000000000000 then
    raise exception 'Montant invalide' using errcode = '22023';
  end if;
  return query
    select c.rate, c.rule_id
      from public.compute_commission_rate(p_scope, p_category, p_partner, p_amount, coalesce(p_date, current_date)) as c;
end
$$;

revoke execute on function public.admin_compute_commission_rate(text, text, uuid, numeric, date) from public, anon;
grant execute on function public.admin_compute_commission_rate(text, text, uuid, numeric, date) to authenticated, service_role;

revoke execute on function public.compute_commission_rate(text, text, uuid, numeric, date) from public, anon, authenticated;
grant execute on function public.compute_commission_rate(text, text, uuid, numeric, date) to service_role;

commit;

-- ============================================================================
-- RETOUR ARRIÈRE (à exécuter seulement en cas de problème) :
-- begin;
-- grant execute on function public.compute_commission_rate(text, text, uuid, numeric, date) to authenticated;
-- drop function if exists public.admin_compute_commission_rate(text, text, uuid, numeric, date);
-- alter policy audit_super_admin_read on public.audit_logs to public;
-- alter policy market_listings_seller_insert on public.market_listings to public;
-- grant execute on function public.is_committee() to public, anon;
-- grant execute on function public.is_farm_member(uuid) to public, anon;
-- grant execute on function public.is_farm_owner(uuid) to public;
-- grant execute on function public.is_field_member(uuid) to public, anon;
-- grant execute on function public.is_pro() to public, anon;
-- grant execute on function public.is_super_admin() to anon;
-- commit;
