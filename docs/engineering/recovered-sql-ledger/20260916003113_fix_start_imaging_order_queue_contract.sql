create or replace function public.start_imaging_order(_imaging_order_id uuid)
returns public.imaging_orders
language plpgsql
security definer
set search_path = public
as $function$
declare
  v public.imaging_orders%rowtype;
begin
  update public.imaging_orders
  set status='in_progress', started_at=coalesce(started_at, now()), updated_at=now()
  where id=_imaging_order_id
  returning * into v;

  if not found then
    raise exception 'Imaging order not found';
  end if;

  update public.department_queues
  set status='claimed', claimed_by=auth.uid(), assigned_to=auth.uid(), updated_at=now()
  where service_order_id=v.service_order_id;

  return v;
end;
$function$;

revoke execute on function public.start_imaging_order(uuid) from public, anon;
grant execute on function public.start_imaging_order(uuid) to authenticated, service_role;
