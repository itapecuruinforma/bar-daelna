Attempting to perform the InitializeDefaultDrives operation on the 'FileSystem' provider failed.
create or replace function public.register_bar_movement(
  p_product_id uuid,p_movement_type text,p_quantity numeric,p_unit_cost numeric,
  p_source text,p_notes text default null
) returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_owner uuid:=auth.uid(); v_product products%rowtype; v_balance numeric; v_id uuid; v_amount numeric;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  if p_movement_type not in ('purchase','own_use','loss','adjustment_in','adjustment_out','return') then raise exception 'Tipo de movimentação inválido.'; end if;
  if p_quantity is null or p_quantity<=0 then raise exception 'Quantidade inválida.'; end if;
  if p_unit_cost is not null and p_unit_cost<0 then raise exception 'Custo inválido.'; end if;
  if p_source not in ('legacy_stock','investment_1000','regular','unknown') then raise exception 'Origem inválida.'; end if;
  select * into v_product from products where id=p_product_id and owner_id=v_owner and active for update;
  if not found then raise exception 'Produto indisponível para esta conta.'; end if;
  if p_movement_type in ('own_use','loss','adjustment_out') then
    select coalesce(sum(case when movement_type in ('purchase','adjustment_in','return') then quantity else -quantity end),0) into v_balance from inventory_movements where owner_id=v_owner and product_id=p_product_id;
    if v_balance<p_quantity then raise exception 'Estoque insuficiente.'; end if;
  end if;
  insert into inventory_movements(owner_id,product_id,movement_type,quantity,unit_cost,source,notes)
  values(v_owner,p_product_id,p_movement_type,p_quantity,p_unit_cost,p_source,p_notes) returning id into v_id;
  if p_movement_type='purchase' and p_unit_cost is not null then
    v_amount:=round(p_quantity*p_unit_cost,2);
    if v_amount>0 then
      insert into financial_entries(owner_id,entry_type,amount,account_bucket,description,notes)
      values(v_owner,'expense',v_amount,case when p_source='investment_1000' then 'investment_1000' else 'operational' end,'Compra de '||v_product.name,p_notes);
      if p_source='investment_1000' then
        insert into investment_ledger(owner_id,event_type,amount,product_id,quantity,notes)
        values(v_owner,'purchase',v_amount,p_product_id,p_quantity,coalesce(p_notes,'Compra de '||v_product.name));
      end if;
    end if;
  end if;
  return v_id;
end;
$$;

create or replace function public.record_employee_payment(
  p_employee_id uuid,p_payment_type text,p_amount numeric,p_paid_at date,p_notes text default null
) returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare v_owner uuid:=auth.uid(); v_employee employees%rowtype; v_id uuid; v_date timestamptz;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  if p_payment_type not in ('advance','salary','adjustment','substitution') then raise exception 'Tipo de pagamento inválido.'; end if;
  if p_amount is null or p_amount<=0 then raise exception 'Valor inválido.'; end if;
  select * into v_employee from employees where id=p_employee_id and owner_id=v_owner and active for update;
  if not found then raise exception 'Funcionária indisponível para esta conta.'; end if;
  v_date:=coalesce(p_paid_at,current_date)::timestamp at time zone 'America/Sao_Paulo';
  insert into employee_payments(owner_id,employee_id,payment_type,amount,paid_at,notes)
  values(v_owner,p_employee_id,p_payment_type,p_amount,v_date,p_notes) returning id into v_id;
  insert into financial_entries(owner_id,entry_type,amount,account_bucket,description,occurred_at,notes)
  values(v_owner,'expense',p_amount,'operational',case when p_payment_type='salary' then 'Salário · ' else 'Pagamento · ' end||v_employee.name,v_date,p_notes);
  return v_id;
end;
$$;

revoke all on function public.register_bar_movement(uuid,text,numeric,numeric,text,text) from public;
revoke all on function public.record_employee_payment(uuid,text,numeric,date,text) from public;
grant execute on function public.register_bar_movement(uuid,text,numeric,numeric,text,text) to authenticated;
grant execute on function public.record_employee_payment(uuid,text,numeric,date,text) to authenticated;

