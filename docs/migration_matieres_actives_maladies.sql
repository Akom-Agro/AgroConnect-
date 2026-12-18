-- Lot duly-38 : matières actives indicatives par maladie (aucune marque, aucune dose). Idempotente.
alter table public.plant_diseases add column if not exists chemical_control text not null default 'non_renseigne';
do $$ begin
  if not exists (select 1 from pg_constraint where conname='plant_diseases_chemical_control_check') then
    alter table public.plant_diseases add constraint plant_diseases_chemical_control_check check (chemical_control in ('possible','aucune','non_renseigne'));
  end if; end $$;

create table if not exists public.disease_active_ingredients (
  id uuid primary key default gen_random_uuid(),
  disease_id uuid not null references public.plant_diseases(id) on delete cascade,
  ingredient_id uuid not null references public.active_ingredients(id) on delete cascade,
  role text not null default 'autre' check (role in ('preventif_contact','systemique_curatif','biologique','autre')),
  rank int not null default 1 check (rank between 1 and 20),
  mode_group text check (mode_group is null or char_length(mode_group)<=20),
  resistance_note text check (resistance_note is null or char_length(resistance_note)<=300),
  source text not null default 'Connaissance agronomique générale (classification FRAC/IRAC) — à valider par le comité technique' check (char_length(source)<=300),
  status text not null default 'a_valider' check (status in ('a_valider','valide','rejete')),
  validated_by uuid references auth.users(id),
  validated_at timestamptz,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  unique (disease_id, ingredient_id)
);
alter table public.disease_active_ingredients enable row level security;
revoke all on public.disease_active_ingredients from anon;
grant select on public.disease_active_ingredients to authenticated;
grant insert, update, delete on public.disease_active_ingredients to authenticated;

drop policy if exists dai_select on public.disease_active_ingredients;
create policy dai_select on public.disease_active_ingredients for select to authenticated using (
  public.is_admin() or public.is_committee()
  or (status <> 'rejete' and exists (select 1 from public.active_ingredients a where a.id = ingredient_id and a.legal_status <> 'interdit')));
drop policy if exists dai_write_ins on public.disease_active_ingredients;
create policy dai_write_ins on public.disease_active_ingredients for insert to authenticated with check (public.is_admin() or public.is_committee());
drop policy if exists dai_write_upd on public.disease_active_ingredients;
create policy dai_write_upd on public.disease_active_ingredients for update to authenticated using (public.is_admin() or public.is_committee()) with check (public.is_admin() or public.is_committee());
drop policy if exists dai_write_del on public.disease_active_ingredients;
create policy dai_write_del on public.disease_active_ingredients for delete to authenticated using (public.is_admin() or public.is_committee());

-- Validation : seul un membre du comité peut passer « valide »
create or replace function public.dai_guard() returns trigger language plpgsql set search_path=public as $$
begin
  if new.status='valide' and not public.is_committee() then
    raise exception 'Seul un membre du comité technique peut valider';
  end if;
  if new.status='valide' then new.validated_by:=auth.uid(); new.validated_at:=now();
  else new.validated_by:=null; new.validated_at:=null; end if;
  return new;
end $$;
revoke execute on function public.dai_guard() from public, anon, authenticated;
drop trigger if exists dai_guard_trg on public.disease_active_ingredients;
create trigger dai_guard_trg before insert or update on public.disease_active_ingredients for each row execute function public.dai_guard();

-- Maladies sans solution chimique (virus, bactéries, physiologique)
update public.plant_diseases set chemical_control='aucune'
 where disease_name in ('Striure du maïs','Bactériose vasculaire du manioc','Mosaïque africaine du manioc','Flétrissement bactérien','Flétrissement fusarien','Nécrose apicale','Virus TYLCV')
    or disease_name ilike '%TYLCV%' or disease_name ilike 'striure%' or disease_name ilike 'bactériose%' or disease_name ilike 'mosaïque%'
    or disease_name ilike 'flétrissement%' or disease_name ilike 'nécrose apicale%';
update public.plant_diseases set chemical_control='possible' where chemical_control='non_renseigne';

-- Nouvelles matières actives (statut légal NON vérifié)
insert into public.active_ingredients (name, family, legal_status, notes)
select v.n, v.f, 'non_verifie', 'Ajoutée à titre indicatif (lot 38) — homologation au Cameroun à vérifier'
from (values
 ('Métalaxyl-M','fongicide'),('Cymoxanil','fongicide'),('Diméthomorphe','fongicide'),('Azoxystrobine','fongicide'),
 ('Difénoconazole','fongicide'),('Propiconazole','fongicide'),('Cyproconazole','fongicide'),
 ('Chlorantraniliprole','insecticide'),('Spinétorame','insecticide'),('Spinosad','insecticide'),
 ('Bacillus thuringiensis','insecticide'),('Beauveria bassiana','insecticide')) v(n,f)
where not exists (select 1 from public.active_ingredients a where lower(a.name)=lower(v.n));

-- Liaisons indicatives (toutes « a_valider », ordre = indicatif)
with m(plant, dis, ing, role, rk, grp, note) as (values
 ('Tomate','mildiou','Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('Tomate','mildiou','Hydroxyde de cuivre','preventif_contact',2,'FRAC M1','Contact préventif'),
 ('Tomate','mildiou','Cymoxanil','systemique_curatif',3,'FRAC 27','Alterner les groupes ; ne pas répéter seul'),
 ('Tomate','mildiou','Diméthomorphe','systemique_curatif',4,'FRAC 40','Alterner les groupes'),
 ('Tomate','mildiou','Métalaxyl-M','systemique_curatif',5,'FRAC 4','Résistance fréquente : toujours en association/alternance'),
 ('Tomate','alternariose','Mancozèbe','preventif_contact',1,'FRAC M3',null),
 ('Tomate','alternariose','Hydroxyde de cuivre','preventif_contact',2,'FRAC M1',null),
 ('Tomate','alternariose','Azoxystrobine','systemique_curatif',3,'FRAC 11','Risque de résistance : limiter les applications'),
 ('Tomate','alternariose','Difénoconazole','systemique_curatif',4,'FRAC 3','Alterner avec un autre groupe'),
 ('Tomate','septoriose','Mancozèbe','preventif_contact',1,'FRAC M3',null),
 ('Tomate','septoriose','Hydroxyde de cuivre','preventif_contact',2,'FRAC M1',null),
 ('Tomate','septoriose','Difénoconazole','systemique_curatif',3,'FRAC 3','Alterner avec un autre groupe'),
 ('Tomate','tuta','Émamectine benzoate','systemique_curatif',1,'IRAC 6','Alterner les groupes IRAC'),
 ('Tomate','tuta','Chlorantraniliprole','systemique_curatif',2,'IRAC 28','Alterner les groupes IRAC'),
 ('Tomate','tuta','Spinosad','systemique_curatif',3,'IRAC 5','Alterner les groupes IRAC'),
 ('Tomate','tuta','Bacillus thuringiensis','biologique',4,'IRAC 11A','Biologique, faible risque'),
 ('Tomate','tuta','Abamectine','systemique_curatif',5,'IRAC 6','Même groupe que l''émamectine : ne pas enchaîner'),
 ('Cacao','pourriture brune','Hydroxyde de cuivre','preventif_contact',1,'FRAC M1',null),
 ('Cacao','pourriture brune','Métalaxyl-M','systemique_curatif',2,'FRAC 4','Toujours associé au cuivre'),
 ('Café','anthracnose','Hydroxyde de cuivre','preventif_contact',1,'FRAC M1',null),
 ('Café','anthracnose','Azoxystrobine','systemique_curatif',2,'FRAC 11','Limiter les applications'),
 ('Café','anthracnose','Cyproconazole','systemique_curatif',3,'FRAC 3',null),
 ('Café','rouille','Hydroxyde de cuivre','preventif_contact',1,'FRAC M1',null),
 ('Café','rouille','Cyproconazole','systemique_curatif',2,'FRAC 3',null),
 ('Café','rouille','Azoxystrobine','systemique_curatif',3,'FRAC 11','Limiter les applications'),
 ('Maïs','chenille légionnaire','Émamectine benzoate','systemique_curatif',1,'IRAC 6','Alterner les groupes IRAC'),
 ('Maïs','chenille légionnaire','Chlorantraniliprole','systemique_curatif',2,'IRAC 28','Alterner les groupes IRAC'),
 ('Maïs','chenille légionnaire','Spinétorame','systemique_curatif',3,'IRAC 5','Alterner les groupes IRAC'),
 ('Maïs','chenille légionnaire','Bacillus thuringiensis','biologique',4,'IRAC 11A','Biologique, faible risque'),
 ('Maïs','chenille légionnaire','Lambda-cyhalothrine','systemique_curatif',5,'IRAC 3A','Résistance signalée : en dernier recours'),
 ('Plantain','cercosporiose','Mancozèbe','preventif_contact',1,'FRAC M3',null),
 ('Plantain','cercosporiose','Propiconazole','systemique_curatif',2,'FRAC 3','Alterner avec un autre groupe'),
 ('Plantain','cercosporiose','Difénoconazole','systemique_curatif',3,'FRAC 3','Même groupe que le propiconazole : ne pas enchaîner'),
 ('Plantain','cercosporiose','Azoxystrobine','systemique_curatif',4,'FRAC 11','Limiter les applications'),
 ('Plantain','charançon','Beauveria bassiana','biologique',1,null,'Seule option indiquée ici ; insecticides chimiques risqués : voir un technicien'))
insert into public.disease_active_ingredients (disease_id, ingredient_id, role, rank, mode_group, resistance_note)
select d.id, a.id, m.role, m.rk, m.grp, m.note
from m
join public.plant_diseases d on d.plant_name = m.plant and d.disease_name ilike '%'||m.dis||'%'
join public.active_ingredients a on lower(a.name)=lower(m.ing)
on conflict (disease_id, ingredient_id) do nothing;
