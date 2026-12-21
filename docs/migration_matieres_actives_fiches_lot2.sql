-- DulyAgrivia — lot duly-68 (21/12/2026) : matières actives rattachées à 58 fiches maladies (statut a_valider). Idempotent. Appliquée via apply_migration (matieres_actives_fiches_lot2).
-- Aucune dose. Ordre = indicatif (FRAC/IRAC), à confirmer par le comité. Matières interdites exclues.
with grp(pat, excl, ing, role, rnk, mg, note) as (values
 ('^mildiou','du mil$|tournesol|basilic','Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^mildiou','du mil$|tournesol|basilic','Hydroxyde de cuivre','preventif_contact',2,'FRAC M1','Contact préventif'),
 ('^mildiou','du mil$|tournesol|basilic','Cymoxanil','systemique_curatif',3,'FRAC 27','Alterner les groupes ; ne pas répéter seul'),
 ('^mildiou','du mil$|tournesol|basilic','Diméthomorphe','systemique_curatif',4,'FRAC 40','Alterner les groupes'),
 ('^mildiou','du mil$|tournesol|basilic','Métalaxyl-M','systemique_curatif',5,'FRAC 4','Résistance fréquente : toujours en association/alternance'),
 ('^o.dium','coriandre','Difénoconazole','systemique_curatif',1,'FRAC 3','Alterner avec un autre groupe'),
 ('^o.dium','coriandre','Azoxystrobine','systemique_curatif',2,'FRAC 11','Risque de résistance : limiter les applications'),
 ('^rouille',null,'Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^rouille',null,'Propiconazole','systemique_curatif',2,'FRAC 3','Alterner avec un autre groupe'),
 ('^rouille',null,'Azoxystrobine','systemique_curatif',3,'FRAC 11','Limiter les applications'),
 ('^anthracnose',null,'Hydroxyde de cuivre','preventif_contact',1,'FRAC M1','Contact préventif'),
 ('^anthracnose',null,'Mancozèbe','preventif_contact',2,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^anthracnose',null,'Azoxystrobine','systemique_curatif',3,'FRAC 11','Limiter les applications'),
 ('^anthracnose',null,'Difénoconazole','systemique_curatif',4,'FRAC 3','Alterner avec un autre groupe'),
 ('^cercospor',null,'Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^cercospor',null,'Propiconazole','systemique_curatif',2,'FRAC 3','Alterner avec un autre groupe'),
 ('^cercospor',null,'Difénoconazole','systemique_curatif',3,'FRAC 3','Même groupe que le propiconazole : ne pas enchaîner'),
 ('^cercospor',null,'Azoxystrobine','systemique_curatif',4,'FRAC 11','Limiter les applications'),
 ('^(alternariose|septoriose)','st.via','Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^(alternariose|septoriose)','st.via','Hydroxyde de cuivre','preventif_contact',2,'FRAC M1','Contact préventif'),
 ('^(alternariose|septoriose)','st.via','Difénoconazole','systemique_curatif',3,'FRAC 3','Alterner avec un autre groupe'),
 ('^teigne',null,'Émamectine benzoate','systemique_curatif',1,'IRAC 6','Alterner les groupes IRAC'),
 ('^teigne',null,'Chlorantraniliprole','systemique_curatif',2,'IRAC 28','Alterner les groupes IRAC'),
 ('^teigne',null,'Spinosad','systemique_curatif',3,'IRAC 5','Alterner les groupes IRAC'),
 ('^teigne',null,'Bacillus thuringiensis','biologique',4,'IRAC 11A','Biologique, faible risque'),
 ('^chenille l.gionnaire',null,'Émamectine benzoate','systemique_curatif',1,'IRAC 6','Alterner les groupes IRAC'),
 ('^chenille l.gionnaire',null,'Chlorantraniliprole','systemique_curatif',2,'IRAC 28','Alterner les groupes IRAC'),
 ('^chenille l.gionnaire',null,'Spinétorame','systemique_curatif',3,'IRAC 5','Alterner les groupes IRAC'),
 ('^chenille l.gionnaire',null,'Bacillus thuringiensis','biologique',4,'IRAC 11A','Biologique, faible risque'),
 ('^chenille l.gionnaire',null,'Lambda-cyhalothrine','systemique_curatif',5,'IRAC 3A','Résistance signalée : en dernier recours'),
 ('^tavelure',null,'Mancozèbe','preventif_contact',1,'FRAC M3','Contact : protège, ne guérit pas'),
 ('^tavelure',null,'Difénoconazole','systemique_curatif',2,'FRAC 3','Alterner avec un autre groupe'),
 ('^pyriculariose',null,'Azoxystrobine','systemique_curatif',1,'FRAC 11','Limiter les applications'),
 ('^pyriculariose',null,'Difénoconazole','systemique_curatif',2,'FRAC 3','Alterner avec un autre groupe'),
 ('^gommose',null,'Hydroxyde de cuivre','preventif_contact',1,'FRAC M1','Contact préventif'),
 ('^gommose',null,'Métalaxyl-M','systemique_curatif',2,'FRAC 4','Toujours associé au cuivre')
)
insert into public.disease_active_ingredients (disease_id, ingredient_id, role, rank, mode_group, resistance_note)
select p.id, a.id, g.role, g.rnk, g.mg, g.note
from grp g
join public.plant_diseases p on p.sector='agriculture' and p.disease_name ~* g.pat and (g.excl is null or p.disease_name !~* g.excl)
join public.active_ingredients a on a.name = g.ing and a.legal_status <> 'interdit'
where not exists (select 1 from public.disease_active_ingredients d where d.disease_id = p.id);

update public.plant_diseases p set chemical_control='possible'
where p.sector='agriculture' and p.chemical_control='non_renseigne'
  and exists (select 1 from public.disease_active_ingredients d where d.disease_id=p.id);

update public.plant_diseases p set chemical_control='aucune'
where p.sector='agriculture' and p.chemical_control='non_renseigne'
  and p.validated=false
  and p.disease_name ~* '^(mosa.que|virus|rosette|striure|flétrissement|maladie de panama|greening|fusariose|bact.riose|dépérissement)'
  and not exists (select 1 from public.disease_active_ingredients d where d.disease_id=p.id);
