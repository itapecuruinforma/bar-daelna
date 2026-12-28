Attempting to perform the InitializeDefaultDrives operation on the 'FileSystem' provider failed.
create or replace function public.cancel_bar_sale(p_sale_id uuid,p_reason text default null)
returns void
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_owner uuid:=auth.uid();
  v_sale sales%rowtype;
  v_item record;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  select * into v_sale from sales where id=p_sale_id and owner_id=v_owner for update;
  if not found or v_sale.payment_status='cancelled' then raise exception 'Venda não encontrada ou já cancelada.'; end if;
  for v_item in select product_id,quantity from sale_items where sale_id=p_sale_id and owner_id=v_owner loop
    insert into inventory_movements(owner_id,product_id,movement_type,quantity,source,reference_id,notes)
    values(v_owner,v_item.product_id,'return',v_item.quantity,'regular',p_sale_id,'Devolução por cancelamento da venda');
  end loop;
  if v_sale.amount_received>0 then
    insert into financial_entries(owner_id,entry_type,amount,payment_method,account_bucket,description,related_sale_id,notes)
    values(v_owner,'expense',v_sale.amount_received,v_sale.payment_method,'operational','Estorno da venda '||left(p_sale_id::text,8),p_sale_id,p_reason);
  end if;
  update sales set payment_status='cancelled',notes=concat_ws(E'\n',nullif(notes,''),case when nullif(trim(p_reason),'') is not null then 'Cancelamento: '||trim(p_reason) end) where id=p_sale_id;
end;
$$;
revoke all on function public.cancel_bar_sale(uuid,text) from public;
grant execute on function public.cancel_bar_sale(uuid,text) to authenticated;

