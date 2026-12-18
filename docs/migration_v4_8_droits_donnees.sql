-- =====================================================================
-- DulyAgrivia — V4-8 (18/12/2026) — Droits sur les données personnelles
-- Dossier maître V4 §5 et dossier unique §19 : export et suppression à la demande.
-- Additive : ne supprime ni ne modifie aucune table existante.
-- =====================================================================

-- 1. Demandes de l'utilisateur (export / suppression) traitées par l'administration
create table if not exists public.account_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('export','suppression')),
  status text not null default 'en_attente' check (status in ('en_attente','en_cours','traitee','refusee')),
  reason text check (reason is null or char_length(reason) <= 500),
  admin_note text check (admin_note is null or char_length(admin_note) <= 500),
  created_at timestamptz not null default now(),
  handled_at timestamptz,
  handled_by uuid references auth.users(id) on delete set null
);
-- une seule demande ouverte de chaque type par utilisateur
create unique index if not exists account_requests_open_uniq
  on public.account_requests(user_id, kind) where status in ('en_attente','en_cours');

alter table public.account_requests enable row level security;

drop policy if exists account_requests_select on public.account_requests;
create policy account_requests_select on public.account_requests for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists account_requests_insert on public.account_requests;
create policy account_requests_insert on public.account_requests for insert to authenticated
  with check (user_id = auth.uid() and status = 'en_attente' and handled_at is null and handled_by is null and admin_note is null);

drop policy if exists account_requests_update_admin on public.account_requests;
create policy account_requests_update_admin on public.account_requests for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

revoke all on public.account_requests from anon;
grant select, insert, update on public.account_requests to authenticated;

-- 2. Export des données de l'appelant (uniquement SES données)
create or replace function public.export_my_data()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  res jsonb;
begin
  if uid is null then
    raise exception 'Non connecté' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'genere_le', now(),
    'compte', (select jsonb_build_object('id',p.id,'nom',p.full_name,'telephone',p.phone,'role',p.role,'pays',p.country,'ville',p.city,'abonnement',p.plan,'pro_expire_le',p.pro_expires_at,'code_parrainage',p.referral_code,'cree_le',p.created_at)
               from public.profiles p where p.id = uid),
    'exploitations', coalesce((select jsonb_agg(to_jsonb(f)) from public.farms f where f.owner_id = uid), '[]'::jsonb),
    'champs', coalesce((select jsonb_agg(to_jsonb(fl)) from public.fields fl join public.farms f on f.id = fl.farm_id where f.owner_id = uid), '[]'::jsonb),
    'troupeaux', coalesce((select jsonb_agg(to_jsonb(h)) from public.herds h join public.farms f on f.id = h.farm_id where f.owner_id = uid), '[]'::jsonb),
    'taches', coalesce((select jsonb_agg(to_jsonb(t)) from public.tasks t join public.farms f on f.id = t.farm_id where f.owner_id = uid), '[]'::jsonb),
    'produits_et_materiel', coalesce((select jsonb_agg(to_jsonb(i)) from public.farm_inputs i join public.farms f on f.id = i.farm_id where f.owner_id = uid), '[]'::jsonb),
    'traitements', coalesce((select jsonb_agg(to_jsonb(tr)) from public.treatments tr where tr.created_by = uid), '[]'::jsonb),
    'diagnostics', coalesce((select jsonb_agg(to_jsonb(d)) from public.ai_diagnoses d where d.user_id = uid), '[]'::jsonb),
    'offres_marche', coalesce((select jsonb_agg(to_jsonb(m)) from public.market_listings m where m.seller_id = uid), '[]'::jsonb),
    'appels_offres', coalesce((select jsonb_agg(to_jsonb(td)) from public.tenders td where td.buyer_id = uid), '[]'::jsonb),
    'propositions', coalesce((select jsonb_agg(to_jsonb(r)) from public.tender_responses r where r.producer_id = uid), '[]'::jsonb),
    'ventes', coalesce((select jsonb_agg(to_jsonb(s)) from public.sales s where s.seller_id = uid or s.buyer_id = uid), '[]'::jsonb),
    'paiements', coalesce((select jsonb_agg(jsonb_build_object('id',pi.id,'objet',pi.purpose,'montant',pi.amount,'devise',pi.currency,'statut',pi.status,'prestataire',pi.provider,'periode',pi.period,'date',pi.created_at)) from public.payment_intents pi where pi.user_id = uid), '[]'::jsonb),
    'parrainage', coalesce((select jsonb_agg(to_jsonb(rf)) from public.referrals rf where rf.referrer_user_id = uid or rf.referred_user_id = uid), '[]'::jsonb),
    'echanges', coalesce((select jsonb_agg(to_jsonb(cp)) from public.coop_posts cp where cp.author_id = uid), '[]'::jsonb),
    'reponses', coalesce((select jsonb_agg(to_jsonb(cr)) from public.coop_replies cr where cr.author_id = uid), '[]'::jsonb),
    'avis', coalesce((select jsonb_agg(to_jsonb(a)) from public.app_feedback a where a.user_id = uid), '[]'::jsonb),
    'notifications', coalesce((select jsonb_agg(to_jsonb(n)) from public.notifications n where n.user_id = uid), '[]'::jsonb),
    'demandes_compte', coalesce((select jsonb_agg(to_jsonb(q)) from public.account_requests q where q.user_id = uid), '[]'::jsonb)
  ) into res;

  insert into public.audit_logs(user_id, action, table_name, record_id, details)
  values (uid, 'export_my_data', 'profiles', uid, jsonb_build_object('source','self_service'));

  return res;
end;
$$;

revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;
