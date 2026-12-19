-- Lot 50 / V4-16 : journal d'audit unifié (déclencheurs). Additif ; ne bloque jamais l'opération métier.
create or replace function public.audit_row_change() returns trigger language plpgsql security definer set search_path=public as $$
declare r jsonb; o jsonb; d jsonb:='{}'::jsonb; k text; rid uuid;
begin
  r:=case when tg_op='DELETE' then to_jsonb(old) else to_jsonb(new) end;
  o:=case when tg_op='UPDATE' then to_jsonb(old) else null end;
  foreach k in array tg_argv loop
    if r ? k then
      if o is not null then
        if (r->k) is distinct from (o->k) then d:=d||jsonb_build_object(k,jsonb_build_object('avant',o->k,'apres',r->k)); end if;
      else d:=d||jsonb_build_object(k,r->k); end if;
    end if;
  end loop;
  if tg_op='UPDATE' and d='{}'::jsonb then return null; end if;
  begin rid:=(r->>'id')::uuid; exception when others then rid:=null; end;
  begin
    insert into public.audit_logs(user_id,action,table_name,record_id,details)
    values(auth.uid(), tg_table_name||'_'||lower(tg_op), tg_table_name, rid, d);
  exception when others then
    raise warning 'audit_row_change: %', sqlerrm;
  end;
  return null;
end $$;
revoke all on function public.audit_row_change() from public, anon, authenticated;

drop trigger if exists audit_payment_intents on public.payment_intents;
create trigger audit_payment_intents after insert or update on public.payment_intents for each row execute function public.audit_row_change('status','amount','currency','purpose');
drop trigger if exists audit_profiles on public.profiles;
create trigger audit_profiles after update on public.profiles for each row execute function public.audit_row_change('role','plan','pro_expires_at');
drop trigger if exists audit_farms on public.farms;
create trigger audit_farms after delete on public.farms for each row execute function public.audit_row_change('name','owner_id');
drop trigger if exists audit_fields on public.fields;
create trigger audit_fields after delete on public.fields for each row execute function public.audit_row_change('name','farm_id');
drop trigger if exists audit_herds on public.herds;
create trigger audit_herds after delete on public.herds for each row execute function public.audit_row_change('name','farm_id','headcount');
drop trigger if exists audit_worker_fields on public.worker_fields;
create trigger audit_worker_fields after insert or delete on public.worker_fields for each row execute function public.audit_row_change('user_id','field_id');
drop trigger if exists audit_harvest_records on public.harvest_records;
create trigger audit_harvest_records after delete on public.harvest_records for each row execute function public.audit_row_change('field_id','quantity_kg','lost_kg');
drop trigger if exists audit_farm_costs on public.farm_costs;
create trigger audit_farm_costs after delete on public.farm_costs for each row execute function public.audit_row_change('farm_id','category','amount');
drop trigger if exists audit_account_requests on public.account_requests;
create trigger audit_account_requests after insert or update on public.account_requests for each row execute function public.audit_row_change('kind','status');
drop trigger if exists audit_herd_events on public.herd_events;
create trigger audit_herd_events after insert on public.herd_events for each row execute function public.audit_row_change('herd_id','kind','quantity');
revoke all on public.audit_logs from anon;
