-- V4-9 (CFE, côté DulyAgrivia) — journal des faits financiers + interrupteur d'envoi. NON APPLIQUÉE tant que la connexion n'est pas sur AgroConnect.
-- Additive. Aucun envoi tant que cfe_config.envoi_actif = false (défaut).

create table if not exists public.cfe_config (
  id int primary key check (id = 1),
  envoi_actif boolean not null default false,
  updated_by uuid,
  updated_at timestamptz not null default now()
);
insert into public.cfe_config (id) values (1) on conflict (id) do nothing;
alter table public.cfe_config enable row level security;
revoke all on public.cfe_config from anon, authenticated;
grant select, update on public.cfe_config to authenticated;
drop policy if exists cfe_config_select on public.cfe_config;
create policy cfe_config_select on public.cfe_config for select to authenticated using (public.is_super_admin());
drop policy if exists cfe_config_update on public.cfe_config;
create policy cfe_config_update on public.cfe_config for update to authenticated using (public.is_super_admin()) with check (public.is_super_admin() and id = 1);

create table if not exists public.cfe_outbox (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (event_type in ('pro_payment_confirmed','pro_payment_refunded')),
  schema_version int not null default 1,
  payload jsonb not null,
  idempotency_key text not null unique,
  occurred_at timestamptz not null default now(),
  status text not null default 'a_envoyer' check (status in ('a_envoyer','envoye','echec')),
  attempts int not null default 0,
  last_error text,
  cfe_statut text,
  sent_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.cfe_outbox enable row level security;
revoke all on public.cfe_outbox from anon, authenticated;
grant select on public.cfe_outbox to authenticated;
drop policy if exists cfe_outbox_select on public.cfe_outbox;
create policy cfe_outbox_select on public.cfe_outbox for select to authenticated using (public.is_super_admin());

-- Journal en ajout seulement : le contenu d'un fait ne change jamais ; seules les colonnes de suivi d'envoi évoluent ; aucune suppression.
create or replace function public.cfe_outbox_guard() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'DELETE' then raise exception 'Le journal des faits ne peut pas être supprimé'; end if;
  if new.id <> old.id or new.event_type <> old.event_type or new.payload <> old.payload or new.idempotency_key <> old.idempotency_key
     or new.occurred_at <> old.occurred_at or new.schema_version <> old.schema_version or new.created_at <> old.created_at then
    raise exception 'Le contenu d''un fait est immuable';
  end if;
  return new;
end $$;
revoke execute on function public.cfe_outbox_guard() from public, anon, authenticated;
drop trigger if exists cfe_outbox_guard_trg on public.cfe_outbox;
create trigger cfe_outbox_guard_trg before update or delete on public.cfe_outbox for each row execute function public.cfe_outbox_guard();

-- Déclencheur : un paiement PRO passé à « successful » ou « refunded » écrit UN fait (idempotent par paiement + statut).
create or replace function public.cfe_fait_paiement() returns trigger language plpgsql security definer set search_path = public as $$
declare cur text; amt text; per text;
begin
  if new.purpose is distinct from 'abonnement_pro' then return null; end if;
  if new.status is not distinct from old.status then return null; end if;
  if new.status not in ('successful','refunded') then return null; end if;
  cur := case upper(coalesce(new.currency,'')) when 'FCFA' then 'XAF' else upper(coalesce(new.currency,'')) end;
  amt := case when new.amount = trunc(new.amount) then new.amount::bigint::text else new.amount::text end;
  per := case when new.period = 'annuel' then 'annual' else 'monthly' end;
  insert into public.cfe_outbox (event_type, payload, idempotency_key, occurred_at)
  values (case new.status when 'successful' then 'pro_payment_confirmed' else 'pro_payment_refunded' end,
          jsonb_build_object('reference_interne', new.id::text, 'utilisateur_ref', new.user_id::text, 'periode', per,
                             'montant_fcfa', amt, 'devise', cur, 'zone_source', 'agrivia'),
          'agrivia:pro:' || new.id::text || ':' || new.status, now())
  on conflict (idempotency_key) do nothing;
  return null;
end $$;
revoke execute on function public.cfe_fait_paiement() from public, anon, authenticated;
drop trigger if exists z_cfe_fait_paiement on public.payment_intents;
create trigger z_cfe_fait_paiement after update on public.payment_intents for each row execute function public.cfe_fait_paiement();
