-- V4-28 (22/12/2026) : PRO impossible à obtenir sans paiement. Appliquée en base (migrations v4_28 et v4_28b). Idempotente.
-- 1) Le paiement simulé est coupé, et réservé au super admin même s'il est rallumé.
update public.payment_gateway_config set sim_enabled = false, updated_at = now() where id = 1;

create or replace function public.sim_confirm_payment(p_intent uuid)
returns text language plpgsql security definer set search_path to 'public' as $function$
declare pi record; enabled boolean;
begin
  if not coalesce(public.is_super_admin(), false) then raise exception 'Simulation réservée au super administrateur'; end if;
  select sim_enabled into enabled from public.payment_gateway_config where id=1;
  if not coalesce(enabled,false) then raise exception 'Le mode simulation est désactivé'; end if;
  select * into pi from public.payment_intents where id=p_intent and user_id=auth.uid() for update;
  if pi.id is null then raise exception 'Paiement introuvable'; end if;
  if pi.status not in ('pending','non_configure') then raise exception 'Paiement déjà traité'; end if;
  update public.payment_intents set status='successful', provider_reference='SIM-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)), updated_at=now() where id=p_intent;
  insert into public.payment_status_log(payment_intent_id,old_status,new_status,source,note) values (p_intent,pi.status,'successful','simulation','PAIEMENT SIMULÉ — aucun argent réel');
  return 'ok';
end $function$;

-- 2) Anti-rejeu : le navigateur ne peut ni créer une demande « notchpay » ni fournir une référence de paiement
--    (seules les fonctions serveur le font), et une référence ne sert qu'une fois.
alter policy payment_intents_insert on public.payment_intents
  with check (
    user_id = auth.uid()
    and status = any (array['non_configure'::text, 'pending'::text])
    and provider <> 'notchpay'
    and provider_reference is null
  );

create unique index if not exists payment_intents_provider_ref_uidx
  on public.payment_intents (provider_reference) where provider_reference is not null;
