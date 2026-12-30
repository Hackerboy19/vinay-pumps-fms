# Schema reference

Generated from the database after all migrations ran. Do not edit by hand:
change a migration, then run `tools/schema_reference.sql` again.

66 tables. Types: `amount` = numeric(14,2), `qty` = numeric(14,3), `rate` = numeric(14,4), `pct` = numeric(5,2) from 0 to 100.


## users

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes |  |
| `full_name` | text | yes |  |
| `phone` | text |  |  |
| `language` | text | yes | default `'en'::text` |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE RESTRICT`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Check: `CHECK ((btrim(full_name) <> ''::text))`
- Check: `CHECK ((language = ANY (ARRAY['en'::text, 'hi'::text])))`
- Check: `CHECK ((phone ~ '^\+91[6-9][0-9]{9}$'::text))`
- Triggers: `trg_audit`, `trg_touch`

## companies

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `status` | text | yes | default `'trial'::text` |
| `legal_name` | text | yes |  |
| `trade_name` | text |  |  |
| `address_line1` | text | yes |  |
| `address_line2` | text |  |  |
| `city` | text | yes |  |
| `state_code` | character(2) | yes |  |
| `pincode` | text | yes |  |
| `phone` | text |  |  |
| `email` | text |  |  |
| `pan` | text |  |  |
| `cin` | text |  |  |
| `gst_registered` | boolean | yes | default `true` |
| `gstin` | text |  |  |
| `udyam_no` | text |  |  |
| `bank_name` | text |  |  |
| `bank_account_no` | text |  |  |
| `bank_ifsc` | text |  |  |
| `invoice_terms` | text |  |  |
| `logo_path` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Check: `CHECK ((bank_ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'::text))`
- Check: `CHECK (((NOT gst_registered) OR (gstin IS NOT NULL)))`
- Check: `CHECK (((gstin IS NULL) OR ("left"(gstin, 2) = (state_code)::text)))`
- Check: `CHECK (((gstin IS NULL) OR app.gstin_ok(gstin)))`
- Check: `CHECK ((btrim(legal_name) <> ''::text))`
- Check: `CHECK ((pan ~ '^[A-Z]{5}[0-9]{4}[A-Z]$'::text))`
- Check: `CHECK ((pincode ~ '^[1-9][0-9]{5}$'::text))`
- Check: `CHECK ((state_code ~ '^[0-9]{2}$'::text))`
- Check: `CHECK ((status = ANY (ARRAY['trial'::text, 'active'::text, 'past_due'::text, 'read_only'::text, 'closed'::text])))`
- Check: `CHECK ((udyam_no ~ '^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$'::text))`
- Triggers: `trg_audit`, `trg_touch`

## roles

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((code = ANY (ARRAY['owner'::text, 'accountant'::text, 'store'::text, 'production'::text, 'hr'::text, 'sales'::text, 'viewer'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## company_members

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |
| `user_id` | uuid | yes |  |
| `role_id` | uuid | yes |  |
| `employee_id` | uuid |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, role_id) REFERENCES roles(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (user_id) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, user_id)`
- Triggers: `trg_audit`, `trg_touch`

## company_modules

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |
| `module` | text | yes |  |
| `is_on` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, module)`
- Check: `CHECK ((module = ANY (ARRAY['masters_parties'::text, 'masters_items'::text, 'masters_employees'::text, 'masters_other'::text, 'sales'::text, 'receipts_payments'::text, 'purchases'::text, 'dispatch'::text, 'stock'::text, 'production'::text, 'attendance'::text, 'payroll'::text, 'expenses'::text, 'maintenance'::text, 'cash_bank'::text, 'reports'::text, 'admin'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## platform_staff

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `user_id` | uuid | yes |  |
| `staff_role` | text | yes | default `'support'::text` |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |

- Primary key: `PRIMARY KEY (user_id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (user_id) REFERENCES users(id)`
- Check: `CHECK ((staff_role = ANY (ARRAY['admin'::text, 'support'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## role_permissions

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `role_id` | uuid | yes |  |
| `module` | text | yes |  |
| `can_view` | boolean | yes | default `false` |
| `can_create` | boolean | yes | default `false` |
| `can_approve` | boolean | yes | default `false` |
| `can_cancel` | boolean | yes | default `false` |
| `own_only` | boolean | yes | default `false` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, role_id) REFERENCES roles(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, role_id, module)`
- Check: `CHECK ((can_view OR (NOT (can_create OR can_approve OR can_cancel))))`
- Check: `CHECK ((module = ANY (ARRAY['masters_parties'::text, 'masters_items'::text, 'masters_employees'::text, 'masters_other'::text, 'sales'::text, 'receipts_payments'::text, 'purchases'::text, 'dispatch'::text, 'stock'::text, 'production'::text, 'attendance'::text, 'payroll'::text, 'expenses'::text, 'maintenance'::text, 'cash_bank'::text, 'reports'::text, 'admin'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## financial_years

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `label` | text | yes |  |
| `short_label` | text | yes |  |
| `start_date` | date | yes |  |
| `end_date` | date | yes |  |
| `is_closed` | boolean | yes | default `false` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, end_date)`
- Unique: `UNIQUE (company_id, label)`
- Unique: `UNIQUE (company_id, short_label)`
- Unique: `UNIQUE (company_id, start_date)`
- Check: `CHECK ((end_date = (((start_date + '1 year'::interval) - '1 day'::interval))::date))`
- Check: `CHECK ((label ~ '^[0-9]{4}-[0-9]{2}$'::text))`
- Check: `CHECK ((short_label ~ '^[0-9]{2}-[0-9]{2}$'::text))`
- Check: `CHECK (((EXTRACT(month FROM start_date) = (4)::numeric) AND (EXTRACT(day FROM start_date) = (1)::numeric)))`
- Triggers: `trg_audit`, `trg_touch`

## period_locks

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `fy_id` | uuid | yes |  |
| `month` | date | yes |  |
| `locked_at` | timestamp with time zone | yes | default `now()` |
| `locked_by` | uuid |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (locked_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, month)`
- Check: `CHECK ((EXTRACT(day FROM month) = (1)::numeric))`
- Triggers: `trg_audit`, `trg_touch`

## number_series

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `doc_type` | text | yes |  |
| `fy_id` | uuid | yes |  |
| `prefix` | text | yes |  |
| `next_no` | integer | yes | default `1` |
| `pad` | integer | yes | default `4` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, doc_type, fy_id)`
- Unique: `UNIQUE (company_id, prefix, fy_id)`
- Check: `CHECK ((doc_type = ANY (ARRAY['opening'::text, 'gst_invoice'::text, 'non_gst_invoice'::text, 'receipt'::text, 'dispatch'::text, 'sales_return'::text, 'purchase_bill'::text, 'supplier_payment'::text, 'purchase_return'::text, 'production_batch'::text, 'stock_adjustment'::text, 'expense'::text, 'maintenance_job'::text, 'transfer'::text, 'other_cash'::text, 'advance'::text, 'salary_payment'::text])))`
- Check: `CHECK ((next_no > 0))`
- Check: `CHECK (((pad >= 3) AND (pad <= 6)))`
- Check: `CHECK ((prefix ~ '^[A-Z]{2,4}$'::text))`
- Triggers: `trg_audit`, `trg_touch`

## settings

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `key` | text | yes |  |
| `value` | jsonb | yes |  |
| `description` | text | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (company_id, key)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Check: `CHECK ((key ~ '^[a-z][a-z0-9_]*$'::text))`
- Triggers: `trg_audit`, `trg_touch`

## audit_log

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | bigint | yes |  |
| `logged_at` | timestamp with time zone | yes | default `clock_timestamp()` |
| `company_id` | uuid |  |  |
| `user_id` | uuid |  |  |
| `table_name` | text | yes |  |
| `row_id` | text | yes |  |
| `action` | text | yes |  |
| `old_values` | jsonb |  |  |
| `new_values` | jsonb |  |  |
| `reason` | text |  |  |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (user_id) REFERENCES users(id)`
- Check: `CHECK ((action = ANY (ARRAY['insert'::text, 'update'::text, 'delete'::text, 'post'::text, 'cancel'::text, 'approve'::text, 'reject'::text, 'lock'::text, 'unlock'::text, 'login'::text, 'export'::text, 'import'::text])))`
- Triggers: `trg_forbid_change`, `trg_forbid_truncate`

## attachments

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `table_name` | text | yes |  |
| `row_id` | uuid | yes |  |
| `file_path` | text | yes |  |
| `file_name` | text | yes |  |
| `mime_type` | text | yes |  |
| `size_bytes` | integer | yes |  |
| `uploaded_at` | timestamp with time zone | yes | default `now()` |
| `uploaded_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (uploaded_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, file_path)`
- Check: `CHECK ((mime_type = ANY (ARRAY['image/jpeg'::text, 'image/png'::text, 'application/pdf'::text])))`
- Check: `CHECK (((size_bytes >= 1) AND (size_bytes <= 5242880)))`
- Triggers: `trg_audit`

## units

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `decimals` | smallint | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((code ~ '^[A-Z]{2,5}$'::text))`
- Check: `CHECK ((decimals = ANY (ARRAY[0, 2, 3])))`
- Triggers: `trg_audit`, `trg_touch`

## locations

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `type` | text | yes |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((code ~ '^[A-Z0-9_]{2,12}$'::text))`
- Check: `CHECK ((type = ANY (ARRAY['raw_store'::text, 'shop_floor'::text, 'finished_store'::text, 'rejected'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## parties

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `name_key` | text |  | generated: `app.name_key(name)` |
| `legal_name` | text |  |  |
| `is_customer` | boolean | yes | default `false` |
| `is_supplier` | boolean | yes | default `false` |
| `is_transporter` | boolean | yes | default `false` |
| `is_service_provider` | boolean | yes | default `false` |
| `contact_person` | text |  |  |
| `phone` | text |  |  |
| `alt_phone` | text |  |  |
| `email` | text |  |  |
| `address_line1` | text |  |  |
| `address_line2` | text |  |  |
| `city` | text |  |  |
| `state_code` | character(2) |  |  |
| `pincode` | text |  |  |
| `gst_treatment` | text | yes | default `'unregistered'::text` |
| `gstin` | text |  |  |
| `pan` | text |  |  |
| `udyam_no` | text |  |  |
| `msme_category` | text | yes | default `'none'::text` |
| `credit_days` | integer | yes | default `0` |
| `credit_limit` | amount |  |  |
| `is_active` | boolean | yes | default `true` |
| `notes` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((alt_phone ~ '^\+91[6-9][0-9]{9}$'::text))`
- Check: `CHECK ((is_customer OR is_supplier OR is_transporter OR is_service_provider))`
- Check: `CHECK (((gst_treatment = 'registered'::text) = (gstin IS NOT NULL)))`
- Check: `CHECK (((gstin IS NULL) OR ((state_code)::text = "left"(gstin, 2))))`
- Check: `CHECK (((gstin IS NULL) OR (pan IS NULL) OR (substr(gstin, 3, 10) = pan)))`
- Check: `CHECK (((NOT is_customer) OR (state_code IS NOT NULL)))`
- Check: `CHECK ((code ~ '^P[0-9]{4,6}$'::text))`
- Check: `CHECK (((credit_days >= 0) AND (credit_days <= 365)))`
- Check: `CHECK (((credit_limit)::numeric >= (0)::numeric))`
- Check: `CHECK ((email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'::text))`
- Check: `CHECK ((gst_treatment = ANY (ARRAY['registered'::text, 'unregistered'::text])))`
- Check: `CHECK (((gstin IS NULL) OR app.gstin_ok(gstin)))`
- Check: `CHECK ((msme_category = ANY (ARRAY['micro'::text, 'small'::text, 'medium'::text, 'none'::text])))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Check: `CHECK ((length(notes) <= 500))`
- Check: `CHECK ((pan ~ '^[A-Z]{5}[0-9]{4}[A-Z]$'::text))`
- Check: `CHECK ((phone ~ '^\+91[6-9][0-9]{9}$'::text))`
- Check: `CHECK ((pincode ~ '^[1-9][0-9]{5}$'::text))`
- Check: `CHECK ((state_code ~ '^[0-9]{2}$'::text))`
- Check: `CHECK ((udyam_no ~ '^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$'::text))`
- Unique index: `(company_id, name_key)`
- Unique index: `(company_id, gstin) WHERE (gstin IS NOT NULL)`
- Triggers: `trg_audit`, `trg_touch`

## items

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `name_key` | text |  | generated: `app.name_key(name)` |
| `item_type` | text | yes |  |
| `unit_id` | uuid | yes |  |
| `hsn_code` | text |  |  |
| `tax_category` | text | yes | default `'taxable'::text` |
| `gst_rate` | pct | yes | default `0` |
| `sale_rate` | rate |  |  |
| `purchase_rate` | rate |  |  |
| `reorder_level` | qty |  |  |
| `is_stocked` | boolean | yes | default `true` |
| `is_serialized` | boolean | yes | default `false` |
| `warranty_months` | integer |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((tax_category = 'taxable'::text) OR ((gst_rate)::numeric = (0)::numeric)))`
- Check: `CHECK (((item_type <> 'charge'::text) OR (NOT is_stocked)))`
- Check: `CHECK (((tax_category <> 'taxable'::text) OR (hsn_code IS NOT NULL)))`
- Check: `CHECK ((code ~ '^[A-Z]{2}-[0-9]{4,6}$'::text))`
- Check: `CHECK ((hsn_code ~ '^([0-9]{4}\|[0-9]{6}\|[0-9]{8})$'::text))`
- Check: `CHECK ((item_type = ANY (ARRAY['raw_material'::text, 'finished_good'::text, 'semi_finished'::text, 'consumable'::text, 'spare'::text, 'packing'::text, 'scrap'::text, 'charge'::text])))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Check: `CHECK (((purchase_rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((reorder_level)::numeric >= (0)::numeric))`
- Check: `CHECK (((sale_rate)::numeric >= (0)::numeric))`
- Check: `CHECK ((tax_category = ANY (ARRAY['taxable'::text, 'exempt'::text, 'nil_rated'::text, 'non_gst'::text])))`
- Check: `CHECK (((warranty_months >= 0) AND (warranty_months <= 120)))`
- Unique index: `(company_id, name_key)`
- Triggers: `trg_audit`, `trg_touch`

## unit_conversions

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `item_id` | uuid |  |  |
| `from_unit_id` | uuid | yes |  |
| `to_unit_id` | uuid | yes |  |
| `factor` | numeric(18,6) | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, from_unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, to_unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((from_unit_id <> to_unit_id))`
- Check: `CHECK ((factor > (0)::numeric))`
- Unique index: `(company_id, from_unit_id, to_unit_id) WHERE (item_id IS NULL)`
- Unique index: `(company_id, item_id, from_unit_id, to_unit_id) WHERE (item_id IS NOT NULL)`
- Triggers: `trg_audit`, `trg_touch`

## bom

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `product_id` | uuid | yes |  |
| `version` | integer | yes |  |
| `output_qty` | qty | yes | default `1` |
| `is_active` | boolean | yes | default `true` |
| `notes` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, product_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, product_id, version)`
- Check: `CHECK ((length(notes) <= 500))`
- Check: `CHECK (((output_qty)::numeric > (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, product_id) WHERE is_active`
- Triggers: `trg_audit`, `trg_touch`

## bom_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `bom_id` | uuid | yes |  |
| `component_id` | uuid | yes |  |
| `qty_per_output` | qty | yes |  |
| `unit_id` | uuid | yes |  |
| `scrap_pct` | pct | yes | default `0` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, bom_id) REFERENCES bom(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, component_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, bom_id, component_id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((qty_per_output)::numeric > (0)::numeric))`
- Triggers: `trg_audit`, `trg_touch`

## departments

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `name` | text | yes |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## shifts

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `name` | text | yes |  |
| `start_time` | time without time zone | yes |  |
| `end_time` | time without time zone | yes |  |
| `break_minutes` | integer | yes | default `0` |
| `standard_hours` | numeric(4,2) | yes |  |
| `crosses_midnight` | boolean |  | generated: `(end_time <= start_time)` |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK (((break_minutes >= 0) AND (break_minutes <= 240)))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Check: `CHECK (((standard_hours > (0)::numeric) AND (standard_hours <= (24)::numeric)))`
- Triggers: `trg_audit`, `trg_touch`

## employees

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `emp_code` | text | yes |  |
| `name` | text | yes |  |
| `phone` | text |  |  |
| `designation` | text |  |  |
| `department_id` | uuid |  |  |
| `default_shift_id` | uuid |  |  |
| `joined_on` | date | yes |  |
| `left_on` | date |  |  |
| `bank_account_no` | text |  |  |
| `bank_ifsc` | text |  |  |
| `uan_no` | text |  |  |
| `esic_no` | text |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, default_shift_id) REFERENCES shifts(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, department_id) REFERENCES departments(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, emp_code)`
- Check: `CHECK ((bank_ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'::text))`
- Check: `CHECK (((left_on IS NULL) OR (left_on >= joined_on)))`
- Check: `CHECK ((emp_code ~ '^E[0-9]{4,6}$'::text))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Check: `CHECK ((phone ~ '^\+91[6-9][0-9]{9}$'::text))`
- Triggers: `trg_audit`, `trg_touch`

## employee_rates

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `employee_id` | uuid | yes |  |
| `effective_from` | date | yes |  |
| `pay_type` | text | yes |  |
| `base_rate` | amount | yes |  |
| `ot_rate` | amount |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, employee_id, effective_from)`
- Check: `CHECK (((base_rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((ot_rate)::numeric >= (0)::numeric))`
- Check: `CHECK ((pay_type = ANY (ARRAY['monthly'::text, 'daily'::text, 'piece_rate'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## machines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `make` | text |  |  |
| `model` | text |  |  |
| `serial_no` | text |  |  |
| `location_id` | uuid |  |  |
| `purchased_on` | date |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((code ~ '^M[0-9]{3,5}$'::text))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## accounts

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `name` | text | yes |  |
| `type` | text | yes |  |
| `bank_name` | text |  |  |
| `account_last4` | text |  |  |
| `ifsc` | text |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((account_last4 ~ '^[0-9]{4}$'::text))`
- Check: `CHECK (((type <> 'bank'::text) OR (bank_name IS NOT NULL)))`
- Check: `CHECK ((ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'::text))`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Check: `CHECK ((type = ANY (ARRAY['cash'::text, 'bank'::text, 'wallet'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## expense_categories

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `name` | text | yes |  |
| `name_key` | text |  | generated: `app.name_key(name)` |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name_key)`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## payment_modes

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `code` | text | yes |  |
| `name` | text | yes |  |
| `is_cash` | boolean | yes | default `false` |
| `needs_reference` | boolean | yes | default `false` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, code)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((code = ANY (ARRAY['cash'::text, 'bank'::text, 'upi'::text, 'cheque'::text, 'neft_rtgs'::text, 'other'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## holidays

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `holiday_date` | date | yes |  |
| `name` | text | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, holiday_date)`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## rejection_reasons

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `name` | text | yes |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, name)`
- Check: `CHECK ((btrim(name) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## stock_ledger

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `seq` | bigint | yes |  |
| `posting_date` | date | yes |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `qty` | qty | yes |  |
| `rate` | rate | yes |  |
| `value` | amount | yes |  |
| `txn_type` | text | yes |  |
| `source_table` | text | yes |  |
| `source_id` | uuid | yes |  |
| `source_line_id` | uuid |  |  |
| `is_reversal` | boolean | yes | default `false` |
| `reverses_id` | uuid |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, reverses_id) REFERENCES stock_ledger(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, seq)`
- Check: `CHECK ((is_reversal = (reverses_id IS NOT NULL)))`
- Check: `CHECK ((((value)::numeric = (0)::numeric) OR (sign((value)::numeric) = sign((qty)::numeric))))`
- Check: `CHECK (((qty)::numeric <> (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK ((txn_type = ANY (ARRAY['opening'::text, 'purchase'::text, 'purchase_return'::text, 'production_issue'::text, 'production_output'::text, 'rejection'::text, 'dispatch'::text, 'sales_return'::text, 'adjustment'::text, 'transfer'::text])))`
- Unique index: `(company_id, reverses_id) WHERE (reverses_id IS NOT NULL)`
- Triggers: `trg_forbid_change`, `trg_forbid_truncate`, `trg_guard_insert`

## stock_layers

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `ledger_id` | uuid | yes |  |
| `received_on` | date | yes |  |
| `seq` | bigint | yes |  |
| `rate` | rate | yes |  |
| `qty_received` | qty | yes |  |
| `qty_remaining` | qty | yes |  |
| `value_received` | amount | yes |  |
| `value_remaining` | amount | yes |  |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, ledger_id) REFERENCES stock_ledger(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, ledger_id)`
- Check: `CHECK ((((qty_remaining)::numeric >= (0)::numeric) AND ((qty_remaining)::numeric <= (qty_received)::numeric)))`
- Check: `CHECK ((((value_remaining)::numeric >= (0)::numeric) AND ((value_remaining)::numeric <= (value_received)::numeric)))`
- Check: `CHECK ((((qty_remaining)::numeric > (0)::numeric) OR ((value_remaining)::numeric = (0)::numeric)))`
- Check: `CHECK (((qty_received)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((value_received)::numeric >= (0)::numeric))`
- Triggers: `trg_forbid_delete`, `trg_guard_insert`, `trg_guard_update`

## stock_layer_issues

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `issue_ledger_id` | uuid | yes |  |
| `layer_id` | uuid | yes |  |
| `qty` | qty | yes |  |
| `value` | amount | yes |  |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, issue_ledger_id) REFERENCES stock_ledger(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, layer_id) REFERENCES stock_layers(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, issue_ledger_id, layer_id)`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((value)::numeric >= (0)::numeric))`
- Triggers: `trg_forbid_change`, `trg_guard_insert`

## stock_balances

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `qty_on_hand` | qty | yes | default `0` |
| `value` | amount | yes | default `0` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (company_id, item_id, location_id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Check: `CHECK (((qty_on_hand)::numeric >= (0)::numeric))`
- Check: `CHECK (((value)::numeric >= (0)::numeric))`
- Triggers: `trg_function_only`

## stock_adjustments

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `reason` | text | yes |  |
| `notes` | text |  |  |
| `approved_by` | uuid |  |  |
| `approved_at` | timestamp with time zone |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (approved_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((approved_by IS NULL) = (approved_at IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((length(notes) <= 500))`
- Check: `CHECK ((reason = ANY (ARRAY['opening'::text, 'physical_count'::text, 'damage'::text, 'shortage'::text, 'found'::text, 'rework'::text, 'correction'::text])))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## stock_adjustment_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `adjustment_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `to_location_id` | uuid |  |  |
| `system_qty` | qty |  |  |
| `counted_qty` | qty |  |  |
| `diff_qty` | qty | yes |  |
| `rate` | rate |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, adjustment_id) REFERENCES stock_adjustments(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, to_location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, adjustment_id, line_no)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((((diff_qty)::numeric < (0)::numeric) OR (rate IS NOT NULL)))`
- Check: `CHECK (((to_location_id IS NULL) OR (to_location_id <> location_id)))`
- Check: `CHECK (((to_location_id IS NULL) OR ((diff_qty)::numeric < (0)::numeric)))`
- Check: `CHECK (((counted_qty)::numeric >= (0)::numeric))`
- Check: `CHECK (((diff_qty)::numeric <> (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## sales_invoices

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `bill_type` | text | yes |  |
| `customer_id` | uuid | yes |  |
| `due_date` | date |  |  |
| `is_opening` | boolean | yes | default `false` |
| `opening_ref` | text |  |  |
| `bill_to_name` | text |  |  |
| `bill_to_address` | text |  |  |
| `bill_to_gstin` | text |  |  |
| `bill_to_state_code` | character(2) |  |  |
| `place_of_supply` | character(2) |  |  |
| `is_interstate` | boolean | yes | default `false` |
| `non_gst_reason` | text |  |  |
| `taxable_total` | amount | yes | default `0` |
| `discount_total` | amount | yes | default `0` |
| `cgst_total` | amount | yes | default `0` |
| `sgst_total` | amount | yes | default `0` |
| `igst_total` | amount | yes | default `0` |
| `round_off` | amount | yes | default `0` |
| `grand_total` | amount | yes | default `0` |
| `written_off` | amount | yes | default `0` |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, customer_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((bill_to_state_code ~ '^[0-9]{2}$'::text))`
- Check: `CHECK ((bill_type = ANY (ARRAY['gst'::text, 'non_gst'::text])))`
- Check: `CHECK (((cgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((written_off)::numeric <= (grand_total)::numeric))`
- Check: `CHECK (((bill_type = 'gst'::text) OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric) AND ((igst_total)::numeric = (0)::numeric))))`
- Check: `CHECK (((due_date IS NULL) OR (due_date >= doc_date)))`
- Check: `CHECK ((is_opening = (opening_ref IS NOT NULL)))`
- Check: `CHECK (((NOT is_interstate) OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric))))`
- Check: `CHECK ((is_interstate OR ((igst_total)::numeric = (0)::numeric)))`
- Check: `CHECK (((cgst_total)::numeric = (sgst_total)::numeric))`
- Check: `CHECK (((grand_total)::numeric = (((((taxable_total)::numeric + (cgst_total)::numeric) + (sgst_total)::numeric) + (igst_total)::numeric) + (round_off)::numeric)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((discount_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((grand_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((igst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(non_gst_reason) <= 500))`
- Check: `CHECK ((place_of_supply ~ '^[0-9]{2}$'::text))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((((round_off)::numeric >= '-0.50'::numeric) AND ((round_off)::numeric <= 0.50)))`
- Check: `CHECK (((sgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK (((taxable_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Check: `CHECK (((written_off)::numeric >= (0)::numeric))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_customer_id`, `trg_set_fy`, `trg_touch`

## sales_invoice_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `invoice_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `item_id` | uuid | yes |  |
| `description` | text |  |  |
| `qty` | qty | yes |  |
| `unit_id` | uuid | yes |  |
| `rate` | rate | yes |  |
| `discount` | amount | yes | default `0` |
| `hsn_code` | text |  |  |
| `gst_rate` | pct | yes | default `0` |
| `cgst_amount` | amount | yes | default `0` |
| `sgst_amount` | amount | yes | default `0` |
| `igst_amount` | amount | yes | default `0` |
| `taxable_value` | amount |  | generated: `(round(((qty)::numeric * (rate)::numeric), 2) - (discount)::numeric)` |
| `line_total` | amount |  | generated: `((((round(((qty)::numeric * (rate)::numeric), 2) - (discount)::numeric) + (cgst_amount)::numeric) + (sgst_amount)::numeric) + (igst_amount)::numeric)` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, invoice_id) REFERENCES sales_invoices(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, invoice_id, line_no)`
- Check: `CHECK (((cgst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK (((discount)::numeric <= round(((qty)::numeric * (rate)::numeric), 2)))`
- Check: `CHECK (((cgst_amount)::numeric = (sgst_amount)::numeric))`
- Check: `CHECK ((((igst_amount)::numeric = (0)::numeric) OR ((cgst_amount)::numeric = (0)::numeric)))`
- Check: `CHECK (((discount)::numeric >= (0)::numeric))`
- Check: `CHECK (((igst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((sgst_amount)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## customer_receipts

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `kind` | text | yes | default `'receipt'::text` |
| `refund_of_id` | uuid |  |  |
| `is_opening` | boolean | yes | default `false` |
| `customer_id` | uuid | yes |  |
| `account_id` | uuid | yes |  |
| `mode_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `reference_no` | text |  |  |
| `cheque_date` | date |  |  |
| `cheque_status` | text |  |  |
| `bounced_on` | date |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, customer_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, refund_of_id) REFERENCES customer_receipts(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK (((kind = 'refund'::text) = (refund_of_id IS NOT NULL)))`
- Check: `CHECK ((NOT (is_opening AND (kind = 'refund'::text))))`
- Check: `CHECK ((COALESCE((cheque_status = 'bounced'::text), false) = (bounced_on IS NOT NULL)))`
- Check: `CHECK (((cheque_status IS NULL) OR (cheque_date IS NOT NULL)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK ((cheque_status = ANY (ARRAY['pending'::text, 'cleared'::text, 'bounced'::text])))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((kind = ANY (ARRAY['receipt'::text, 'refund'::text])))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_customer_id`, `trg_set_fy`, `trg_touch`

## receipt_allocations

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `receipt_id` | uuid | yes |  |
| `invoice_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `allocated_at` | timestamp with time zone | yes | default `now()` |
| `allocated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (allocated_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, invoice_id) REFERENCES sales_invoices(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, receipt_id) REFERENCES customer_receipts(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, receipt_id, invoice_id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Triggers: `trg_audit`, `trg_function_only`

## sales_returns

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `bill_type` | text | yes |  |
| `customer_id` | uuid | yes |  |
| `invoice_id` | uuid |  |  |
| `reason` | text | yes |  |
| `is_interstate` | boolean | yes | default `false` |
| `taxable_total` | amount | yes | default `0` |
| `cgst_total` | amount | yes | default `0` |
| `sgst_total` | amount | yes | default `0` |
| `igst_total` | amount | yes | default `0` |
| `round_off` | amount | yes | default `0` |
| `grand_total` | amount | yes | default `0` |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, customer_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, invoice_id) REFERENCES sales_invoices(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((bill_type = ANY (ARRAY['gst'::text, 'non_gst'::text])))`
- Check: `CHECK (((cgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((bill_type = 'gst'::text) OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric) AND ((igst_total)::numeric = (0)::numeric))))`
- Check: `CHECK (((cgst_total)::numeric = (sgst_total)::numeric))`
- Check: `CHECK (((grand_total)::numeric = (((((taxable_total)::numeric + (cgst_total)::numeric) + (sgst_total)::numeric) + (igst_total)::numeric) + (round_off)::numeric)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((grand_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((igst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((btrim(reason) <> ''::text) AND (length(reason) <= 500)))`
- Check: `CHECK ((((round_off)::numeric >= '-0.50'::numeric) AND ((round_off)::numeric <= 0.50)))`
- Check: `CHECK (((sgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK (((taxable_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_customer_id`, `trg_set_fy`, `trg_touch`

## sales_return_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `return_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `invoice_line_id` | uuid |  |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid |  |  |
| `condition` | text | yes | default `'good'::text` |
| `qty` | qty | yes |  |
| `rate` | rate | yes |  |
| `gst_rate` | pct | yes | default `0` |
| `cgst_amount` | amount | yes | default `0` |
| `sgst_amount` | amount | yes | default `0` |
| `igst_amount` | amount | yes | default `0` |
| `taxable_value` | amount |  | generated: `round(((qty)::numeric * (rate)::numeric), 2)` |
| `line_total` | amount |  | generated: `(((round(((qty)::numeric * (rate)::numeric), 2) + (cgst_amount)::numeric) + (sgst_amount)::numeric) + (igst_amount)::numeric)` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, invoice_line_id) REFERENCES sales_invoice_lines(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, return_id) REFERENCES sales_returns(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, return_id, line_no)`
- Check: `CHECK (((cgst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK (((cgst_amount)::numeric = (sgst_amount)::numeric))`
- Check: `CHECK ((((igst_amount)::numeric = (0)::numeric) OR ((cgst_amount)::numeric = (0)::numeric)))`
- Check: `CHECK ((condition = ANY (ARRAY['good'::text, 'damaged'::text])))`
- Check: `CHECK (((igst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((sgst_amount)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## dispatches

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `customer_id` | uuid | yes |  |
| `invoice_id` | uuid |  |  |
| `transporter_id` | uuid |  |  |
| `transporter_name` | text |  |  |
| `vehicle_no` | text |  |  |
| `lr_no` | text |  |  |
| `lr_date` | date |  |  |
| `eway_bill_no` | text |  |  |
| `driver_name` | text |  |  |
| `driver_phone` | text |  |  |
| `freight` | amount |  |  |
| `freight_paid_by` | text |  |  |
| `delivered_on` | date |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, customer_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, invoice_id) REFERENCES sales_invoices(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, transporter_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((delivered_on IS NULL) OR (delivered_on >= doc_date)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((driver_phone ~ '^\+91[6-9][0-9]{9}$'::text))`
- Check: `CHECK ((eway_bill_no ~ '^[0-9]{12}$'::text))`
- Check: `CHECK (((freight)::numeric >= (0)::numeric))`
- Check: `CHECK ((freight_paid_by = ANY (ARRAY['company'::text, 'customer'::text])))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((vehicle_no ~ '^([A-Z]{2}[0-9]{1,2}[A-Z]{0,3}[0-9]{4}\|[0-9]{2}BH[0-9]{4}[A-Z]{1,2})$'::text))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_customer_id`, `trg_party_role_transporter_id`, `trg_set_fy`, `trg_touch`

## dispatch_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `dispatch_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `invoice_line_id` | uuid |  |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `qty` | qty | yes |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, dispatch_id) REFERENCES dispatches(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id, invoice_line_id) REFERENCES sales_invoice_lines(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, dispatch_id, line_no)`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## purchase_bills

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `supplier_id` | uuid | yes |  |
| `supplier_bill_no` | text | yes |  |
| `bill_no_key` | text |  | generated: `app.name_key(supplier_bill_no)` |
| `received_on` | date |  |  |
| `due_date` | date |  |  |
| `is_opening` | boolean | yes | default `false` |
| `has_gst` | boolean | yes | default `true` |
| `is_interstate` | boolean | yes | default `false` |
| `supplier_gstin` | text |  |  |
| `taxable_total` | amount | yes | default `0` |
| `other_charges` | amount | yes | default `0` |
| `cgst_total` | amount | yes | default `0` |
| `sgst_total` | amount | yes | default `0` |
| `igst_total` | amount | yes | default `0` |
| `round_off` | amount | yes | default `0` |
| `grand_total` | amount | yes | default `0` |
| `written_off` | amount | yes | default `0` |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, supplier_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((cgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((written_off)::numeric <= (grand_total)::numeric))`
- Check: `CHECK ((has_gst OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric) AND ((igst_total)::numeric = (0)::numeric))))`
- Check: `CHECK (((due_date IS NULL) OR (due_date >= doc_date)))`
- Check: `CHECK (((NOT is_interstate) OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric))))`
- Check: `CHECK ((is_interstate OR ((igst_total)::numeric = (0)::numeric)))`
- Check: `CHECK (((cgst_total)::numeric = (sgst_total)::numeric))`
- Check: `CHECK (((grand_total)::numeric = ((((((taxable_total)::numeric + (other_charges)::numeric) + (cgst_total)::numeric) + (sgst_total)::numeric) + (igst_total)::numeric) + (round_off)::numeric)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((grand_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((igst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((other_charges)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((((round_off)::numeric >= '-0.99'::numeric) AND ((round_off)::numeric <= 0.99)))`
- Check: `CHECK (((sgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((btrim(supplier_bill_no) <> ''::text))`
- Check: `CHECK (((taxable_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Check: `CHECK (((written_off)::numeric >= (0)::numeric))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Unique index: `(company_id, supplier_id, fy_id, bill_no_key) WHERE (status <> 'cancelled'::text)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_supplier_id`, `trg_set_fy`, `trg_touch`

## purchase_bill_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `bill_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid |  |  |
| `qty` | qty | yes |  |
| `unit_id` | uuid | yes |  |
| `conv_factor` | numeric(18,6) | yes | default `1` |
| `rate` | rate | yes |  |
| `hsn_code` | text |  |  |
| `gst_rate` | pct | yes | default `0` |
| `cgst_amount` | amount | yes | default `0` |
| `sgst_amount` | amount | yes | default `0` |
| `igst_amount` | amount | yes | default `0` |
| `itc_eligible` | boolean | yes | default `true` |
| `taxable_value` | amount |  | generated: `round(((qty)::numeric * (rate)::numeric), 2)` |
| `line_total` | amount |  | generated: `(((round(((qty)::numeric * (rate)::numeric), 2) + (cgst_amount)::numeric) + (sgst_amount)::numeric) + (igst_amount)::numeric)` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, bill_id) REFERENCES purchase_bills(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, bill_id, line_no)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((cgst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK (((cgst_amount)::numeric = (sgst_amount)::numeric))`
- Check: `CHECK ((((igst_amount)::numeric = (0)::numeric) OR ((cgst_amount)::numeric = (0)::numeric)))`
- Check: `CHECK ((conv_factor > (0)::numeric))`
- Check: `CHECK (((igst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((sgst_amount)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## supplier_payments

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `kind` | text | yes | default `'payment'::text` |
| `refund_of_id` | uuid |  |  |
| `is_opening` | boolean | yes | default `false` |
| `supplier_id` | uuid | yes |  |
| `account_id` | uuid | yes |  |
| `mode_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `reference_no` | text |  |  |
| `cheque_date` | date |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, refund_of_id) REFERENCES supplier_payments(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, supplier_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK (((kind = 'refund'::text) = (refund_of_id IS NOT NULL)))`
- Check: `CHECK ((NOT (is_opening AND (kind = 'refund'::text))))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((kind = ANY (ARRAY['payment'::text, 'refund'::text])))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_supplier_id`, `trg_set_fy`, `trg_touch`

## payment_allocations

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `payment_id` | uuid | yes |  |
| `bill_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `allocated_at` | timestamp with time zone | yes | default `now()` |
| `allocated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (allocated_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, bill_id) REFERENCES purchase_bills(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (company_id, payment_id) REFERENCES supplier_payments(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, payment_id, bill_id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Triggers: `trg_audit`, `trg_function_only`

## purchase_returns

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `supplier_id` | uuid | yes |  |
| `bill_id` | uuid |  |  |
| `has_gst` | boolean | yes | default `true` |
| `is_interstate` | boolean | yes | default `false` |
| `reason` | text | yes |  |
| `taxable_total` | amount | yes | default `0` |
| `cgst_total` | amount | yes | default `0` |
| `sgst_total` | amount | yes | default `0` |
| `igst_total` | amount | yes | default `0` |
| `round_off` | amount | yes | default `0` |
| `grand_total` | amount | yes | default `0` |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, bill_id) REFERENCES purchase_bills(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, supplier_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((cgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((has_gst OR (((cgst_total)::numeric = (0)::numeric) AND ((sgst_total)::numeric = (0)::numeric) AND ((igst_total)::numeric = (0)::numeric))))`
- Check: `CHECK (((cgst_total)::numeric = (sgst_total)::numeric))`
- Check: `CHECK (((grand_total)::numeric = (((((taxable_total)::numeric + (cgst_total)::numeric) + (sgst_total)::numeric) + (igst_total)::numeric) + (round_off)::numeric)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((grand_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((igst_total)::numeric >= (0)::numeric))`
- Check: `CHECK (((btrim(reason) <> ''::text) AND (length(reason) <= 500)))`
- Check: `CHECK ((((round_off)::numeric >= '-0.99'::numeric) AND ((round_off)::numeric <= 0.99)))`
- Check: `CHECK (((sgst_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK (((taxable_total)::numeric >= (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_party_role_supplier_id`, `trg_set_fy`, `trg_touch`

## purchase_return_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `return_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `bill_line_id` | uuid |  |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid |  |  |
| `qty` | qty | yes |  |
| `rate` | rate | yes |  |
| `gst_rate` | pct | yes | default `0` |
| `cgst_amount` | amount | yes | default `0` |
| `sgst_amount` | amount | yes | default `0` |
| `igst_amount` | amount | yes | default `0` |
| `taxable_value` | amount |  | generated: `round(((qty)::numeric * (rate)::numeric), 2)` |
| `line_total` | amount |  | generated: `(((round(((qty)::numeric * (rate)::numeric), 2) + (cgst_amount)::numeric) + (sgst_amount)::numeric) + (igst_amount)::numeric)` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, bill_line_id) REFERENCES purchase_bill_lines(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, return_id) REFERENCES purchase_returns(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, return_id, line_no)`
- Check: `CHECK (((cgst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK (((cgst_amount)::numeric = (sgst_amount)::numeric))`
- Check: `CHECK ((((igst_amount)::numeric = (0)::numeric) OR ((cgst_amount)::numeric = (0)::numeric)))`
- Check: `CHECK (((igst_amount)::numeric >= (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((sgst_amount)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## production_batches

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `product_id` | uuid | yes |  |
| `bom_id` | uuid |  |  |
| `shift_id` | uuid | yes |  |
| `supervisor_id` | uuid |  |  |
| `machine_id` | uuid |  |  |
| `output_location_id` | uuid | yes |  |
| `rejected_location_id` | uuid |  |  |
| `planned_qty` | qty |  |  |
| `produced_qty` | qty | yes |  |
| `rejected_qty` | qty | yes | default `0` |
| `good_qty` | qty |  | generated: `((produced_qty)::numeric - (rejected_qty)::numeric)` |
| `rejection_reason_id` | uuid |  |  |
| `material_cost` | amount |  |  |
| `unit_cost` | rate |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, bom_id) REFERENCES bom(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, machine_id) REFERENCES machines(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, output_location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, product_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, rejected_location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, rejection_reason_id) REFERENCES rejection_reasons(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, shift_id) REFERENCES shifts(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, supervisor_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((rejected_qty)::numeric <= (produced_qty)::numeric))`
- Check: `CHECK ((((rejected_qty)::numeric = (0)::numeric) OR (rejected_location_id IS NOT NULL)))`
- Check: `CHECK ((((rejected_qty)::numeric = (0)::numeric) OR (rejection_reason_id IS NOT NULL)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((material_cost)::numeric >= (0)::numeric))`
- Check: `CHECK (((planned_qty)::numeric > (0)::numeric))`
- Check: `CHECK (((produced_qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rejected_qty)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK (((unit_cost)::numeric >= (0)::numeric))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## production_consumption

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `batch_id` | uuid | yes |  |
| `line_no` | integer | yes |  |
| `item_id` | uuid | yes |  |
| `location_id` | uuid | yes |  |
| `qty` | qty | yes |  |
| `unit_id` | uuid | yes |  |
| `rate` | rate |  |  |
| `amount` | amount |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, batch_id) REFERENCES production_batches(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, location_id) REFERENCES locations(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, unit_id) REFERENCES units(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, batch_id, line_no)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric >= (0)::numeric))`
- Check: `CHECK ((line_no > 0))`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_line`, `trg_touch`

## attendance

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `employee_id` | uuid | yes |  |
| `att_date` | date | yes |  |
| `shift_id` | uuid |  |  |
| `status` | text | yes |  |
| `in_at` | timestamp with time zone |  |  |
| `out_at` | timestamp with time zone |  |  |
| `ot_hours` | numeric(5,2) | yes | default `0` |
| `ot_consent` | boolean | yes | default `false` |
| `remarks` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, shift_id) REFERENCES shifts(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, employee_id, att_date)`
- Check: `CHECK (((out_at IS NULL) OR (in_at IS NOT NULL)))`
- Check: `CHECK (((out_at IS NULL) OR (out_at > in_at)))`
- Check: `CHECK (((ot_hours = (0)::numeric) OR (status = ANY (ARRAY['present'::text, 'half_day'::text, 'weekly_off'::text, 'holiday'::text]))))`
- Check: `CHECK (((ot_hours >= (0)::numeric) AND (ot_hours <= (16)::numeric)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['present'::text, 'absent'::text, 'half_day'::text, 'paid_leave'::text, 'unpaid_leave'::text, 'weekly_off'::text, 'holiday'::text])))`
- Triggers: `trg_audit`, `trg_guard_payroll_month`, `trg_touch`

## piece_work

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `employee_id` | uuid | yes |  |
| `work_date` | date | yes |  |
| `item_id` | uuid |  |  |
| `batch_id` | uuid |  |  |
| `description` | text |  |  |
| `qty` | qty | yes |  |
| `rate` | rate | yes |  |
| `amount` | amount |  | generated: `round(((qty)::numeric * (rate)::numeric), 2)` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, batch_id) REFERENCES production_batches(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, item_id) REFERENCES items(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((qty)::numeric > (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_guard_payroll_month`, `trg_touch`

## employee_advances

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `employee_id` | uuid | yes |  |
| `account_id` | uuid | yes |  |
| `mode_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `reference_no` | text |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## payroll_runs

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `month` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `generated_at` | timestamp with time zone |  |  |
| `generated_by` | uuid |  |  |
| `approved_at` | timestamp with time zone |  |  |
| `approved_by` | uuid |  |  |
| `notes` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (approved_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (generated_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, month)`
- Check: `CHECK (((status = 'draft'::text) = (approved_at IS NULL)))`
- Check: `CHECK ((EXTRACT(day FROM month) = (1)::numeric))`
- Check: `CHECK ((length(notes) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'approved'::text, 'paid'::text])))`
- Triggers: `trg_audit`, `trg_touch`

## payroll_lines

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `run_id` | uuid | yes |  |
| `employee_id` | uuid | yes |  |
| `pay_type` | text | yes |  |
| `rate` | amount | yes |  |
| `days_in_month` | smallint | yes |  |
| `payable_days` | numeric(5,2) | yes |  |
| `present_days` | numeric(5,2) | yes | default `0` |
| `half_days` | numeric(5,2) | yes | default `0` |
| `paid_leave_days` | numeric(5,2) | yes | default `0` |
| `unpaid_days` | numeric(5,2) | yes | default `0` |
| `units` | qty | yes | default `0` |
| `ot_hours` | numeric(6,2) | yes | default `0` |
| `ot_rate` | amount | yes | default `0` |
| `basic_pay` | amount | yes | default `0` |
| `ot_pay` | amount | yes | default `0` |
| `other_earnings` | amount | yes | default `0` |
| `gross_pay` | amount |  | generated: `(((basic_pay)::numeric + (ot_pay)::numeric) + (other_earnings)::numeric)` |
| `advance_recovered` | amount | yes | default `0` |
| `other_deductions` | amount | yes | default `0` |
| `net_pay` | amount |  | generated: `(((((basic_pay)::numeric + (ot_pay)::numeric) + (other_earnings)::numeric) - (advance_recovered)::numeric) - (other_deductions)::numeric)` |
| `remarks` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, run_id) REFERENCES payroll_runs(company_id, id) ON DELETE CASCADE`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, run_id, employee_id)`
- Check: `CHECK (((advance_recovered)::numeric >= (0)::numeric))`
- Check: `CHECK (((basic_pay)::numeric >= (0)::numeric))`
- Check: `CHECK ((payable_days <= (days_in_month)::numeric))`
- Check: `CHECK ((((advance_recovered)::numeric + (other_deductions)::numeric) <= (((basic_pay)::numeric + (ot_pay)::numeric) + (other_earnings)::numeric)))`
- Check: `CHECK (((days_in_month >= 28) AND (days_in_month <= 31)))`
- Check: `CHECK ((half_days >= (0)::numeric))`
- Check: `CHECK ((ot_hours >= (0)::numeric))`
- Check: `CHECK (((ot_pay)::numeric >= (0)::numeric))`
- Check: `CHECK (((ot_rate)::numeric >= (0)::numeric))`
- Check: `CHECK (((other_deductions)::numeric >= (0)::numeric))`
- Check: `CHECK (((other_earnings)::numeric >= (0)::numeric))`
- Check: `CHECK ((paid_leave_days >= (0)::numeric))`
- Check: `CHECK ((pay_type = ANY (ARRAY['monthly'::text, 'daily'::text, 'piece_rate'::text])))`
- Check: `CHECK ((payable_days >= (0)::numeric))`
- Check: `CHECK ((present_days >= (0)::numeric))`
- Check: `CHECK (((rate)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK (((units)::numeric >= (0)::numeric))`
- Check: `CHECK ((unpaid_days >= (0)::numeric))`
- Triggers: `trg_audit`, `trg_function_only`, `trg_touch`

## salary_payments

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `payroll_line_id` | uuid | yes |  |
| `account_id` | uuid | yes |  |
| `mode_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `reference_no` | text |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, payroll_line_id) REFERENCES payroll_lines(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## party_ledger

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `seq` | bigint | yes |  |
| `txn_date` | date | yes |  |
| `party_id` | uuid | yes |  |
| `debit` | amount | yes | default `0` |
| `credit` | amount | yes | default `0` |
| `txn_type` | text | yes |  |
| `source_table` | text | yes |  |
| `source_id` | uuid | yes |  |
| `narration` | text |  |  |
| `is_reversal` | boolean | yes | default `false` |
| `reverses_id` | uuid |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, party_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, reverses_id) REFERENCES party_ledger(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, seq)`
- Check: `CHECK ((((debit)::numeric > (0)::numeric) <> ((credit)::numeric > (0)::numeric)))`
- Check: `CHECK ((is_reversal = (reverses_id IS NOT NULL)))`
- Check: `CHECK (((credit)::numeric >= (0)::numeric))`
- Check: `CHECK (((debit)::numeric >= (0)::numeric))`
- Check: `CHECK ((txn_type = ANY (ARRAY['opening'::text, 'invoice'::text, 'receipt'::text, 'customer_refund'::text, 'sales_return'::text, 'bill'::text, 'payment'::text, 'supplier_refund'::text, 'purchase_return'::text, 'cheque_bounce'::text, 'write_off'::text])))`
- Unique index: `(company_id, reverses_id) WHERE (reverses_id IS NOT NULL)`
- Triggers: `trg_forbid_change`, `trg_forbid_truncate`, `trg_guard_insert`

## cash_ledger

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `seq` | bigint | yes |  |
| `txn_date` | date | yes |  |
| `account_id` | uuid | yes |  |
| `money_in` | amount | yes | default `0` |
| `money_out` | amount | yes | default `0` |
| `txn_type` | text | yes |  |
| `source_table` | text | yes |  |
| `source_id` | uuid | yes |  |
| `mode_id` | uuid |  |  |
| `reference_no` | text |  |  |
| `description` | text |  |  |
| `reconciled_on` | date |  |  |
| `statement_ref` | text |  |  |
| `is_reversal` | boolean | yes | default `false` |
| `reverses_id` | uuid |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, reverses_id) REFERENCES cash_ledger(company_id, id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, seq)`
- Check: `CHECK ((((money_in)::numeric > (0)::numeric) <> ((money_out)::numeric > (0)::numeric)))`
- Check: `CHECK ((is_reversal = (reverses_id IS NOT NULL)))`
- Check: `CHECK (((money_in)::numeric >= (0)::numeric))`
- Check: `CHECK (((money_out)::numeric >= (0)::numeric))`
- Check: `CHECK ((txn_type = ANY (ARRAY['opening'::text, 'customer_receipt'::text, 'customer_refund'::text, 'supplier_payment'::text, 'supplier_refund'::text, 'expense'::text, 'salary'::text, 'advance'::text, 'transfer'::text, 'other'::text])))`
- Unique index: `(company_id, reverses_id) WHERE (reverses_id IS NOT NULL)`
- Triggers: `trg_audit`, `trg_forbid_delete`, `trg_forbid_truncate`, `trg_guard_insert`, `trg_guard_update`

## account_transfers

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `from_account_id` | uuid | yes |  |
| `to_account_id` | uuid | yes |  |
| `amount` | amount | yes |  |
| `reference_no` | text |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, from_account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, to_account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK ((from_account_id <> to_account_id))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## other_cash_entries

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `account_id` | uuid | yes |  |
| `direction` | text | yes |  |
| `amount` | amount | yes |  |
| `head` | text | yes |  |
| `mode_id` | uuid |  |  |
| `reference_no` | text |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK ((direction = ANY (ARRAY['in'::text, 'out'::text])))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((head = ANY (ARRAY['capital'::text, 'drawings'::text, 'loan_received'::text, 'loan_repaid'::text, 'interest'::text, 'bank_charges'::text, 'other'::text])))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`

## maintenance_jobs

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `machine_id` | uuid | yes |  |
| `job_type` | text | yes |  |
| `job_status` | text | yes | default `'open'::text` |
| `complaint` | text | yes |  |
| `work_done` | text |  |  |
| `provider_id` | uuid |  |  |
| `parts_cost` | amount | yes | default `0` |
| `labour_cost` | amount | yes | default `0` |
| `total_cost` | amount |  | generated: `((parts_cost)::numeric + (labour_cost)::numeric)` |
| `downtime_hours` | numeric(7,2) | yes | default `0` |
| `started_at` | timestamp with time zone |  |  |
| `completed_at` | timestamp with time zone |  |  |
| `next_due_date` | date |  |  |
| `remarks` | text |  |  |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, machine_id) REFERENCES machines(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, provider_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, doc_no)`
- Check: `CHECK (((completed_at IS NULL) OR (started_at IS NULL) OR (completed_at >= started_at)))`
- Check: `CHECK (((job_status = 'completed'::text) = (completed_at IS NOT NULL)))`
- Check: `CHECK (((btrim(complaint) <> ''::text) AND (length(complaint) <= 500)))`
- Check: `CHECK (((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text)))`
- Check: `CHECK ((downtime_hours >= (0)::numeric))`
- Check: `CHECK ((job_status = ANY (ARRAY['planned'::text, 'open'::text, 'in_progress'::text, 'completed'::text, 'cancelled'::text])))`
- Check: `CHECK ((job_type = ANY (ARRAY['breakdown'::text, 'preventive'::text, 'planned'::text])))`
- Check: `CHECK (((labour_cost)::numeric >= (0)::numeric))`
- Check: `CHECK (((parts_cost)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((length(work_done) <= 1000))`
- Triggers: `trg_audit`, `trg_party_role_provider_id`, `trg_set_fy`, `trg_touch`

## maintenance_schedules

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `machine_id` | uuid | yes |  |
| `task` | text | yes |  |
| `interval_days` | integer | yes |  |
| `last_done_on` | date |  |  |
| `next_due_on` | date |  |  |
| `is_active` | boolean | yes | default `true` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, machine_id) REFERENCES machines(company_id, id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Unique: `UNIQUE (company_id, machine_id, task)`
- Check: `CHECK ((interval_days > 0))`
- Check: `CHECK ((btrim(task) <> ''::text))`
- Triggers: `trg_audit`, `trg_touch`

## cash_day_closes

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `close_date` | date | yes |  |
| `account_id` | uuid | yes |  |
| `system_balance` | amount | yes |  |
| `counted_balance` | amount | yes |  |
| `difference` | amount |  | generated: `((counted_balance)::numeric - (system_balance)::numeric)` |
| `reason` | text |  |  |
| `closed_at` | timestamp with time zone | yes | default `now()` |
| `closed_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (closed_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Unique: `UNIQUE (company_id, close_date, account_id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK ((((counted_balance)::numeric = (system_balance)::numeric) OR (btrim(COALESCE(reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((counted_balance)::numeric >= (0)::numeric))`
- Check: `CHECK ((length(reason) <= 500))`
- Triggers: `trg_audit`, `trg_function_only`

## expenses

| Column | Type | Required | Default or rule |
| --- | --- | --- | --- |
| `id` | uuid | yes | default `gen_random_uuid()` |
| `category_id` | uuid | yes |  |
| `description` | text | yes |  |
| `paid_to` | text |  |  |
| `party_id` | uuid |  |  |
| `employee_id` | uuid |  |  |
| `maintenance_job_id` | uuid |  |  |
| `amount` | amount | yes |  |
| `account_id` | uuid | yes |  |
| `mode_id` | uuid | yes |  |
| `reference_no` | text |  |  |
| `approval_status` | text | yes | default `'not_required'::text` |
| `approved_by` | uuid |  |  |
| `approved_at` | timestamp with time zone |  |  |
| `reject_reason` | text |  |  |
| `remarks` | text |  |  |
| `doc_no` | text |  |  |
| `doc_date` | date | yes |  |
| `fy_id` | uuid | yes |  |
| `status` | text | yes | default `'draft'::text` |
| `posted_at` | timestamp with time zone |  |  |
| `posted_by` | uuid |  |  |
| `cancelled_at` | timestamp with time zone |  |  |
| `cancelled_by` | uuid |  |  |
| `cancel_reason` | text |  |  |
| `version` | integer | yes | default `1` |
| `created_at` | timestamp with time zone | yes | default `now()` |
| `created_by` | uuid |  | default `app.uid()` |
| `updated_at` | timestamp with time zone | yes | default `now()` |
| `updated_by` | uuid |  | default `app.uid()` |
| `company_id` | uuid | yes | default `app.current_company_id()` |

- Primary key: `PRIMARY KEY (id)`
- Foreign key: `FOREIGN KEY (company_id, account_id) REFERENCES accounts(company_id, id)`
- Foreign key: `FOREIGN KEY (approved_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (cancelled_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, category_id) REFERENCES expense_categories(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id) REFERENCES companies(id)`
- Foreign key: `FOREIGN KEY (created_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (company_id, employee_id) REFERENCES employees(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, fy_id) REFERENCES financial_years(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, maintenance_job_id) REFERENCES maintenance_jobs(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, mode_id) REFERENCES payment_modes(company_id, id)`
- Foreign key: `FOREIGN KEY (company_id, party_id) REFERENCES parties(company_id, id)`
- Foreign key: `FOREIGN KEY (posted_by) REFERENCES users(id)`
- Foreign key: `FOREIGN KEY (updated_by) REFERENCES users(id)`
- Unique: `UNIQUE (company_id, id)`
- Check: `CHECK (((amount)::numeric > (0)::numeric))`
- Check: `CHECK ((approval_status = ANY (ARRAY['not_required'::text, 'pending'::text, 'approved'::text, 'rejected'::text])))`
- Check: `CHECK (((approval_status = ANY (ARRAY['approved'::text, 'rejected'::text])) = (approved_at IS NOT NULL)))`
- Check: `CHECK (((approval_status <> 'rejected'::text) OR (btrim(COALESCE(reject_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((status = 'draft'::text) = (doc_no IS NULL)))`
- Check: `CHECK (((status = 'draft'::text) OR (posted_at IS NOT NULL)))`
- Check: `CHECK (((status = 'cancelled'::text) = (cancelled_at IS NOT NULL)))`
- Check: `CHECK (((status <> 'cancelled'::text) OR (btrim(COALESCE(cancel_reason, ''::text)) <> ''::text)))`
- Check: `CHECK (((status <> 'posted'::text) OR (approval_status = ANY (ARRAY['not_required'::text, 'approved'::text]))))`
- Check: `CHECK (((btrim(description) <> ''::text) AND (length(description) <= 500)))`
- Check: `CHECK (((doc_no IS NULL) OR ((length(doc_no) <= 16) AND (doc_no ~ '^[A-Z0-9/-]+$'::text))))`
- Check: `CHECK ((length(paid_to) <= 120))`
- Check: `CHECK (((length(reference_no) >= 4) AND (length(reference_no) <= 30)))`
- Check: `CHECK ((length(reject_reason) <= 500))`
- Check: `CHECK ((length(remarks) <= 500))`
- Check: `CHECK ((status = ANY (ARRAY['draft'::text, 'posted'::text, 'cancelled'::text])))`
- Check: `CHECK ((version > 0))`
- Unique index: `(company_id, fy_id, doc_no) WHERE (doc_no IS NOT NULL)`
- Triggers: `trg_audit`, `trg_guard_doc`, `trg_set_fy`, `trg_touch`
