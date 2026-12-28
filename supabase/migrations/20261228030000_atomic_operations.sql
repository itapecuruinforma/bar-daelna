Attempting to perform the InitializeDefaultDrives operation on the 'FileSystem' provider failed.
create or replace function public.register_bar_sale(
  p_customer_name text,
  p_lines jsonb,
  p_amount_received numeric,
  p_payment_method text,
  p_notes text default null
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_total numeric(12,2) := 0;
  v_sale_id uuid;
  v_line record;
  v_stock numeric;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then raise exception 'Adicione ao menos um produto.'; end if;
  if p_amount_received is null or p_amount_received < 0 then raise exception 'Valor recebido inválido.'; end if;

  for v_line in select (x->>'product_id')::uuid as product_id, (x->>'quantity')::numeric as quantity, (x->>'unit_price')::numeric as unit_price from jsonb_array_elements(p_lines) x loop
    if v_line.quantity <= 0 or v_line.unit_price < 0 then raise exception 'Quantidade ou preço inválido.'; end if;
    if not exists(select 1 from products p where p.id=v_line.product_id and p.owner_id=v_owner and p.active) then raise exception 'Produto indisponível para esta conta.'; end if;
    select coalesce(sum(case when movement_type in ('purchase','adjustment_in','return') then quantity else -quantity end),0) into v_stock from inventory_movements where owner_id=v_owner and product_id=v_line.product_id;
    if v_stock < v_line.quantity then raise exception 'Estoque insuficiente para o produto %.', v_line.product_id; end if;
    v_total := v_total + v_line.quantity * v_line.unit_price;
  end loop;
  v_total := round(v_total,2);
  if p_amount_received > v_total then raise exception 'Valor recebido maior que o total da venda.'; end if;
  if p_amount_received > 0 and p_payment_method not in ('cash','pix','card','other','mixed') then raise exception 'Informe uma forma de pagamento válida.'; end if;

  insert into sales(owner_id,customer_name,total_amount,amount_received,payment_status,payment_method,notes)
  values(v_owner,nullif(trim(p_customer_name),''),v_total,p_amount_received,case when p_amount_received=v_total then 'paid' when p_amount_received>0 then 'partial' else 'fiado' end,case when p_amount_received>0 then p_payment_method else null end,p_notes)
  returning id into v_sale_id;
  for v_line in select (x->>'product_id')::uuid as product_id, (x->>'quantity')::numeric as quantity, (x->>'unit_price')::numeric as unit_price from jsonb_array_elements(p_lines) x loop
    insert into sale_items(owner_id,sale_id,product_id,quantity,unit_price) values(v_owner,v_sale_id,v_line.product_id,v_line.quantity,v_line.unit_price);
    insert into inventory_movements(owner_id,product_id,movement_type,quantity,unit_cost,source,reference_id,notes)
    select v_owner,v_line.product_id,'sale',v_line.quantity,p.purchase_price,'regular',v_sale_id,'Baixa automática da venda' from products p where p.id=v_line.product_id;
  end loop;
  if p_amount_received > 0 then
    insert into financial_entries(owner_id,entry_type,amount,payment_method,account_bucket,description,related_sale_id,notes)
    values(v_owner,'income',p_amount_received,p_payment_method,'operational','Venda '||left(v_sale_id::text,8)||case when nullif(trim(p_customer_name),'') is not null then ' · '||trim(p_customer_name) else '' end,v_sale_id,p_notes);
  end if;
  return v_sale_id;
end;
$$;

create or replace function public.receive_bar_debt(
  p_sale_id uuid,
  p_amount numeric,
  p_payment_method text,
  p_notes text default null
) returns numeric
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_sale sales%rowtype;
  v_remaining numeric;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  if p_amount is null or p_amount <= 0 or p_payment_method not in ('cash','pix','card','other','mixed') then raise exception 'Pagamento inválido.'; end if;
  select * into v_sale from sales where id=p_sale_id and owner_id=v_owner for update;
  if not found or v_sale.payment_status not in ('fiado','partial') then raise exception 'Fiado não encontrado ou já quitado.'; end if;
  v_remaining := v_sale.total_amount-v_sale.amount_received;
  if p_amount > v_remaining then raise exception 'Pagamento maior que o saldo em aberto.'; end if;
  update sales set amount_received=amount_received+p_amount,payment_status=case when amount_received+p_amount>=total_amount then 'paid' else 'partial' end,payment_method=p_payment_method where id=p_sale_id;
  insert into financial_entries(owner_id,entry_type,amount,payment_method,account_bucket,description,related_sale_id,notes)
  values(v_owner,'payment',p_amount,p_payment_method,'operational','Pagamento de fiado · '||coalesce(v_sale.customer_name,'Cliente'),p_sale_id,p_notes);
  return v_remaining-p_amount;
end;
$$;

create or replace function public.confirm_bar_audit(
  p_audited_at date,
  p_counts jsonb,
  p_notes text default null
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_audit_id uuid;
  v_row record;
  v_expected numeric;
  v_difference numeric;
begin
  if v_owner is null then raise exception 'Sessão obrigatória.'; end if;
  if jsonb_typeof(p_counts) <> 'array' then raise exception 'Contagens inválidas.'; end if;
  insert into audits(owner_id,audited_at,status,notes) values(v_owner,p_audited_at,'confirmed',p_notes) returning id into v_audit_id;
  for v_row in select (x->>'product_id')::uuid as product_id,(x->>'physical_quantity')::numeric as physical_quantity from jsonb_array_elements(p_counts) x loop
    if v_row.physical_quantity < 0 or not exists(select 1 from products where id=v_row.product_id and owner_id=v_owner and active) then raise exception 'Produto ou quantidade inválida na auditoria.'; end if;
    select coalesce(sum(case when movement_type in ('purchase','adjustment_in','return') then quantity else -quantity end),0) into v_expected from inventory_movements where owner_id=v_owner and product_id=v_row.product_id;
    v_difference := v_row.physical_quantity-v_expected;
    insert into audit_items(owner_id,audit_id,product_id,physical_quantity,expected_quantity,difference) values(v_owner,v_audit_id,v_row.product_id,v_row.physical_quantity,v_expected,v_difference);
    if v_difference <> 0 then
      insert into inventory_movements(owner_id,product_id,movement_type,quantity,unit_cost,source,occurred_at,reference_id,notes)
      select v_owner,v_row.product_id,case when v_difference>0 then 'adjustment_in' else 'adjustment_out' end,abs(v_difference),p.purchase_price,'regular',p_audited_at::timestamp at time zone 'America/Sao_Paulo',v_audit_id,'Ajuste da auditoria física '||p_audited_at::text from products p where p.id=v_row.product_id;
    end if;
  end loop;
  return v_audit_id;
end;
$$;

revoke all on function public.register_bar_sale(text,jsonb,numeric,text,text) from public;
revoke all on function public.receive_bar_debt(uuid,numeric,text,text) from public;
revoke all on function public.confirm_bar_audit(date,jsonb,text) from public;
grant execute on function public.register_bar_sale(text,jsonb,numeric,text,text) to authenticated;
grant execute on function public.receive_bar_debt(uuid,numeric,text,text) to authenticated;
grant execute on function public.confirm_bar_audit(date,jsonb,text) to authenticated;

