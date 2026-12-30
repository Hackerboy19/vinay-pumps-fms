-- 0011 Reference posting functions: sales invoice.
--
-- These two functions are the pattern for every other document.
-- Every posting or cancelling function:
--   1. checks the permission                       app.require(module, action)
--   2. raises the posting flag for this transaction set_config('app.posting','on',true)
--   3. locks the header row                         select ... for update
--   4. checks status, date (app.assert_doc_date) and masters
--   5. recomputes every figure from the lines (client totals are never trusted)
--   6. takes the document number                    app.next_doc_no(type, date)
--   7. writes the ledger rows
--   8. stamps the header
--   9. logs the action                              app.log_action(...)
-- All of it runs in one transaction: it commits whole or not at all.
-- Error messages start with a stable CODE: the UI maps codes to text in
-- English and Hindi.

create or replace function public.post_sales_invoice(p_id uuid) returns text
language plpgsql security definer set search_path = public, app as
$$
declare
  inv        sales_invoices;
  cust       parties;
  co         companies;
  v_gst      boolean;
  v_pos      char(2);
  v_inter    boolean := false;
  v_bad      text;
  v_taxable  numeric := 0;
  v_discount numeric := 0;
  v_cgst     numeric := 0;
  v_sgst     numeric := 0;
  v_igst     numeric := 0;
  v_sum      numeric;
  v_grand    numeric;
  v_balance  numeric;
  v_no       text;
begin
  perform app.require('sales', 'create');
  perform set_config('app.posting', 'on', true);

  select * into inv from sales_invoices
  where id = p_id and app.in_company(company_id) for update;
  if not found then
    raise exception 'NOT_FOUND: sales invoice %', p_id;
  end if;
  if inv.status <> 'draft' then
    raise exception 'NOT_DRAFT: this sales invoice is already %', inv.status;
  end if;
  perform app.assert_doc_date(inv.doc_date, inv.company_id);

  select * into co from companies where id = inv.company_id;
  if not found then
    raise exception 'NO_COMPANY: set up the company profile first';
  end if;
  select * into cust from parties where id = inv.customer_id;
  if not cust.is_active then
    raise exception 'PARTY_INACTIVE: % is inactive', cust.name;
  end if;

  v_gst := inv.bill_type = 'gst';
  v_pos := coalesce(inv.place_of_supply, cust.state_code);

  if inv.is_opening then
    -- An unpaid invoice carried in at go-live: a total and no lines.
    if exists (select 1 from sales_invoice_lines where invoice_id = p_id) then
      raise exception 'OPENING_HAS_LINES: an opening invoice carries only its total';
    end if;
    v_taxable := inv.grand_total;
    v_sum     := inv.grand_total;
    v_grand   := inv.grand_total;
  else
    if not exists (select 1 from sales_invoice_lines where invoice_id = p_id) then
      raise exception 'NO_LINES: add at least one line';
    end if;

    select string_agg(i.name, ', ') into v_bad
    from sales_invoice_lines l join items i on i.id = l.item_id
    where l.invoice_id = p_id and not i.is_active;
    if v_bad is not null then
      raise exception 'ITEM_INACTIVE: %', v_bad;
    end if;

    select string_agg(i.name, ', ') into v_bad
    from sales_invoice_lines l join items i on i.id = l.item_id
    where l.invoice_id = p_id and l.unit_id <> i.unit_id;
    if v_bad is not null then
      raise exception 'WRONG_UNIT: sell in the stock unit: %', v_bad;
    end if;

    select string_agg(i.name, ', ') into v_bad
    from sales_invoice_lines l
    join items i on i.id = l.item_id
    join units u on u.id = i.unit_id
    where l.invoice_id = p_id and l.qty <> round(l.qty, u.decimals);
    if v_bad is not null then
      raise exception 'QTY_DECIMALS: quantity has too many decimals for: %', v_bad;
    end if;

    if v_gst then
      if not co.gst_registered then
        raise exception 'COMPANY_NOT_REGISTERED: a GST bill needs a GST-registered company';
      end if;
      v_inter := v_pos <> co.state_code;
    else
      select string_agg(i.name, ', ') into v_bad
      from sales_invoice_lines l join items i on i.id = l.item_id
      where l.invoice_id = p_id and i.tax_category = 'taxable';
      if v_bad is not null and btrim(coalesce(inv.non_gst_reason, '')) = '' then
        raise exception 'NON_GST_REASON_REQUIRED: taxable items on a non-GST bill: %', v_bad;
      end if;
    end if;

    -- Freeze the item name, HSN code and GST rate, and compute tax per line.
    update sales_invoice_lines l
    set description = coalesce(nullif(btrim(l.description), ''), i.name),
        hsn_code    = i.hsn_code,
        gst_rate    = case when v_gst and i.tax_category = 'taxable' then i.gst_rate else 0 end,
        cgst_amount = case when v_gst and i.tax_category = 'taxable' and not v_inter
                           then round((round(l.qty * l.rate, 2) - l.discount) * i.gst_rate / 200, 2)
                           else 0 end,
        sgst_amount = case when v_gst and i.tax_category = 'taxable' and not v_inter
                           then round((round(l.qty * l.rate, 2) - l.discount) * i.gst_rate / 200, 2)
                           else 0 end,
        igst_amount = case when v_gst and i.tax_category = 'taxable' and v_inter
                           then round((round(l.qty * l.rate, 2) - l.discount) * i.gst_rate / 100, 2)
                           else 0 end
    from items i
    where i.id = l.item_id and l.invoice_id = p_id;

    select sum(taxable_value), sum(discount), sum(cgst_amount), sum(sgst_amount), sum(igst_amount)
    into v_taxable, v_discount, v_cgst, v_sgst, v_igst
    from sales_invoice_lines where invoice_id = p_id;

    v_sum   := v_taxable + v_cgst + v_sgst + v_igst;
    v_grand := case when coalesce(app.setting_bool('round_invoice_total', inv.company_id), true)
                    then round(v_sum, 0) else v_sum end;
  end if;

  if v_grand <= 0 then
    raise exception 'ZERO_TOTAL: the invoice total must be above zero';
  end if;

  -- Credit limit: blocks only when the setting is on; the UI warns otherwise.
  if cust.credit_limit is not null
     and coalesce(app.setting_bool('block_over_credit_limit', inv.company_id), false)
     and not app.can('admin', 'approve') then
    select coalesce(sum(debit), 0) - coalesce(sum(credit), 0) into v_balance
    from party_ledger where party_id = cust.id;
    if v_balance + v_grand > cust.credit_limit then
      raise exception 'CREDIT_LIMIT: balance % plus this bill % exceeds the limit %',
        v_balance, v_grand, cust.credit_limit;
    end if;
  end if;

  v_no := app.next_doc_no(
            case when inv.is_opening then 'opening'
                 when v_gst then 'gst_invoice'
                 else 'non_gst_invoice' end,
            inv.doc_date, inv.company_id);

  update sales_invoices
  set doc_no             = v_no,
      status             = 'posted',
      posted_at          = now(),
      posted_by          = (select u.id from users u where u.id = auth.uid()),
      bill_to_name       = cust.name,
      bill_to_address    = nullif(concat_ws(', ', cust.address_line1, cust.address_line2,
                                            cust.city, cust.pincode), ''),
      bill_to_gstin      = cust.gstin,
      bill_to_state_code = cust.state_code,
      place_of_supply    = v_pos,
      is_interstate      = v_inter,
      due_date           = coalesce(inv.due_date, inv.doc_date + cust.credit_days),
      taxable_total      = v_taxable,
      discount_total     = v_discount,
      cgst_total         = v_cgst,
      sgst_total         = v_sgst,
      igst_total         = v_igst,
      round_off          = v_grand - v_sum,
      grand_total        = v_grand
  where id = p_id;

  insert into party_ledger (company_id, txn_date, party_id, debit, txn_type, source_table,
                            source_id, narration)
  values (inv.company_id, inv.doc_date, inv.customer_id, v_grand,
          case when inv.is_opening then 'opening' else 'invoice' end,
          'sales_invoices', p_id, v_no);

  perform app.log_action('sales_invoices', p_id, 'post', null,
                         jsonb_build_object('doc_no', v_no, 'grand_total', v_grand),
                         inv.company_id);
  return v_no;
end
$$;

-- Cancels a posted sales invoice by reversal. The number is kept, never reused.
-- Allowed only while the invoice's month is open; after that, issue a credit note.
create or replace function public.cancel_sales_invoice(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public, app as
$$
declare
  inv   sales_invoices;
  v_led party_ledger;
begin
  perform app.require('sales', 'cancel');
  perform set_config('app.posting', 'on', true);

  select * into inv from sales_invoices
  where id = p_id and app.in_company(company_id) for update;
  if not found then
    raise exception 'NOT_FOUND: sales invoice %', p_id;
  end if;
  if inv.status <> 'posted' then
    raise exception 'NOT_POSTED: only a posted invoice can be cancelled (this one is %)', inv.status;
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'REASON_REQUIRED: give a reason for cancelling';
  end if;
  perform app.assert_period_open(inv.doc_date, inv.company_id);

  if exists (select 1 from receipt_allocations where invoice_id = p_id) then
    raise exception 'HAS_RECEIPTS: remove the receipt allocations from % first', inv.doc_no;
  end if;
  if inv.written_off > 0 then
    raise exception 'HAS_WRITE_OFF: % has an amount written off', inv.doc_no;
  end if;
  if exists (select 1 from dispatches where invoice_id = p_id and status = 'posted') then
    raise exception 'HAS_DISPATCH: cancel the dispatch of % or return the goods first', inv.doc_no;
  end if;
  if exists (select 1 from sales_returns where invoice_id = p_id and status = 'posted') then
    raise exception 'HAS_RETURNS: % has a credit note against it', inv.doc_no;
  end if;

  select * into v_led from party_ledger
  where source_table = 'sales_invoices' and source_id = p_id and not is_reversal;

  -- The reversing row carries the invoice's own date, so that month nets to zero.
  insert into party_ledger (company_id, txn_date, party_id, credit, txn_type, source_table,
                            source_id, narration, is_reversal, reverses_id)
  values (inv.company_id, v_led.txn_date, v_led.party_id, v_led.debit, v_led.txn_type, 'sales_invoices', p_id,
          'Cancelled ' || inv.doc_no, true, v_led.id);

  update sales_invoices
  set status        = 'cancelled',
      cancelled_at  = now(),
      cancelled_by  = (select u.id from users u where u.id = auth.uid()),
      cancel_reason = btrim(p_reason)
  where id = p_id;

  perform app.log_action('sales_invoices', p_id, 'cancel', btrim(p_reason),
                         jsonb_build_object('doc_no', inv.doc_no));
end
$$;

revoke execute on function public.post_sales_invoice(uuid) from public, anon;
revoke execute on function public.cancel_sales_invoice(uuid, text) from public, anon;
grant execute on function public.post_sales_invoice(uuid) to authenticated, service_role;
grant execute on function public.cancel_sales_invoice(uuid, text) to authenticated, service_role;
