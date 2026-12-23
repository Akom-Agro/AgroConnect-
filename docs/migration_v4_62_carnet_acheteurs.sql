-- V4-62 (lot 144) : carnet des acheteurs à démarcher (entreprises, industries). Additif, idempotent.
-- Réservé au super administrateur (le promoteur). Aucun message n'est envoyé par la plateforme.
create table if not exists public.buyer_prospects (
  id uuid primary key default gen_random_uuid(),
  company text not null check (char_length(btrim(company)) between 2 and 120),
  sector text check (sector is null or char_length(sector) <= 80),
  products text check (products is null or char_length(products) <= 300),
  city text check (city is null or char_length(city) <= 60),
  contact_name text check (contact_name is null or char_length(contact_name) <= 80),
  phone text check (phone is null or phone ~ '^[0-9+ ().-]{6,30}$'),
  email text check (email is null or (char_length(email) <= 120 and email ~ '^[^@[:space:]?&#]+@[^@[:space:]?&#]+\.[^@[:space:]?&#]+$')),
  website text check (website is null or (char_length(website) <= 200 and website ~* '^https?://[^[:space:]]+$')),
  status text not null default 'a_contacter' check (status in ('a_contacter','contacte','interesse','client','sans_suite')),
  last_contact_date date,
  next_follow_up date,
  notes text check (notes is null or char_length(notes) <= 2000),
  source text check (source is null or char_length(source) <= 300),
  verified boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists buyer_prospects_company_uidx on public.buyer_prospects (lower(btrim(company)));
alter table public.buyer_prospects enable row level security;
revoke all on public.buyer_prospects from anon, authenticated;
grant select, insert, update, delete on public.buyer_prospects to authenticated;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='buyer_prospects' and policyname='buyer_prospects_super_admin') then
    create policy buyer_prospects_super_admin on public.buyer_prospects for all to authenticated
      using (public.is_super_admin()) with check (public.is_super_admin());
  end if;
end $$;

-- Premières fiches : noms et produits cités par la presse, À VÉRIFIER. Aucun numéro ni e-mail inventé.
insert into public.buyer_prospects (company, sector, products, city, notes, source) values
 ('Boissons du Cameroun (SABC)', 'Brasserie', 'maïs, sorgho', 'Douala', 'À vérifier : information de presse. Aucun contact enregistré.', 'https://ecomatin.net/agriculture-durable-boissons-du-cameroun-investit-27-milliards-fcfa-pour-renforcer-les-chaines-de-valeurs-agricoles-au-cameroun'),
 ('Compagnie Fermière du Cameroun', 'Agro-industrie (groupe Boissons du Cameroun)', 'maïs', null, 'À vérifier : information de presse. Ville et contact à trouver.', 'https://www.237online.com/?p=191648'),
 ('Guinness Cameroun', 'Brasserie', 'sorgho', 'Douala', 'À vérifier : information de presse ancienne. Aucun contact enregistré.', 'https://ecomatin.net/gestion-des-approvisionnements-les-entreprises-se-tournent-vers-les-solutions-locales/'),
 ('Nestlé Cameroun', 'Agroalimentaire', 'maïs, manioc', 'Douala', 'À vérifier : information de presse ancienne. Aucun contact enregistré.', 'https://www.camer.be/amp/60408/12:1/cameroon-cameroun-ces-multinationales-qui-misent-sur-la-matiere-premiere-locale.html'),
 ('Neo Industry', 'Transformation du cacao', 'cacao', null, 'À vérifier : information de presse. Ville et contact à trouver.', 'https://www.financialafrik.com/2024/09/09/cameroun-neo-industry-et-le-groupe-samen-envisagent-la-transformation-locale-et-lexportation-de-200-000-tonnes-de-cacao/')
on conflict do nothing;
