-- V4-11 (18/12/2026) — Cahier des charges « comité technique », §2.1 : le Super Admin
-- (ou tout membre autorisé à écrire) ne doit pas pouvoir modifier SILENCIEUSEMENT une règle validée.
-- CONSTAT : les déclencheurs de gouvernance ne couvraient que INSERT/UPDATE ; une règle, un conseil,
-- une fiche culture, une fiche maladie ou une matière active VALIDÉS pouvaient être SUPPRIMÉS.
-- Correctif : suppression refusée pour tout enregistrement validé non démo (on le SUSPEND : il reste conservé pour l'audit).
-- Additif : aucune table ni donnée modifiée ; les lignes de démonstration restent supprimables (purge_demo_data).
create or replace function public.block_delete_validated() returns trigger
language plpgsql security definer set search_path = public as $$
declare j jsonb := to_jsonb(old);
begin
  if coalesce(j->>'is_demo','false') = 'true' then
    return old;
  end if;
  if coalesce(j->>'status','') in ('validee','valide') or coalesce(j->>'validated','false') = 'true' then
    raise exception 'Cet enregistrement est validé : il ne peut pas être supprimé. Suspendez-le (il reste conservé pour l''audit) et créez une nouvelle version.';
  end if;
  return old;
end $$;
revoke all on function public.block_delete_validated() from public, anon, authenticated;

do $$
declare t text;
begin
  foreach t in array array['agro_rules','crop_advice','crop_sheets','plant_diseases','disease_active_ingredients'] loop
    execute format('drop trigger if exists block_delete_validated_trg on public.%I', t);
    execute format('create trigger block_delete_validated_trg before delete on public.%I for each row execute function public.block_delete_validated()', t);
  end loop;
end $$;
