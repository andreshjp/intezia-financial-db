# Design Document

By Andrés Jiménez

Video overview: <https://youtu.be/RSOaSP92AYA>

## Scope

This database was designed to serve as the core financial management system for **Intezia C.A.**, a Venezuelan company specializing in artificial intelligence education, consulting, and automation. The purpose is to consolidate into a single relational database the financial operations that were previously managed across multiple disconnected spreadsheets, enabling real-time visibility, automated record-keeping, and structured analysis.

**Within scope:**

- The company's full chart of accounts, following a double-entry bookkeeping structure
- All financial transactions, classified by type, segment, project, and cost center
- Accounts receivable: clients, projects, and collection records including embedded invoice data
- Accounts payable: suppliers, consultants, and payment records including embedded invoice data
- General expenses not associated with accounts payable (services, utilities, legal, etc.)
- Monthly payroll, broken down by employee with separation of salary and non-salary components (cestaticket and bono de guerra económica) as required by Venezuelan labor law
- Payroll advances and partial payments
- Recurring subscriptions with automatic renewal tracking
- Bank accounts used for payments
- Business segments, projects, and cost centers for operational segmentation

**Outside scope:**

- Tax declarations and regulatory filings (SENIAT, IVSS, FAOV, INCES) — the database stores the data needed to generate them but does not automate the filing process
- Foreign exchange hedging or formal treasury instruments
- Fixed assets, depreciation schedules, and property management
- Budget planning and variance analysis
- Multi-company or consolidated reporting (the system is designed for a single legal entity)
- Real-time bank feed integrations or API connections to financial institutions

## Functional Requirements

**A user should be able to:**

- Record financial transactions using double-entry bookkeeping in both USD (parallel rate) and VES, with optional BCV rate tracking
- Automatically generate accounts receivable records when a collection transaction is posted
- Automatically update accounts payable records when a payment transaction is posted
- Automatically create expense records when an expense transaction is posted
- Automatically link payroll transactions to the corresponding monthly payroll breakdown by employee
- Automatically advance subscription renewal dates when a subscription payment is posted
- Track and update invoice details (number, IVA, ISLR retention, net payment) on receivables, payables, and expenses
- Monitor overdue receivables and upcoming payment obligations
- Analyze revenue, expenses, and net results by period, segment, and project
- Manage employee records with full personal and organizational detail
- Track recurring subscriptions with cost normalization to a monthly equivalent

**Beyond the scope of what a user should be able to do:**

- Modify or delete posted transactions — voiding is the correct operation to preserve audit trail integrity
- Run multi-currency consolidations beyond USD/VES
- Generate formatted financial statements directly from the database — queries return raw data intended for use in reporting tools such as Looker Studio
- Manage user authentication or access control — this is handled at the application layer, not within SQLite

## Representation

### Entities

The database represents the following entities:

**`accounts`** stores the chart of accounts. Each account has an `id` serving as its code (eliminating the redundancy of a separate `code` column), a `name`, and a `type` constrained to one of five values: `Asset`, `Liability`, `Equity`, `Revenue`, or `Expense`. The `CHECK` constraint enforces that only valid account types can be inserted, preventing classification errors that would corrupt financial statements.

**`segments`** represents Intezia's seven operating lines: Talleres Corporativos, Consultoría, Alianza Universitaria, Programas, IA TechDay, Fundación, and Intezia (corporate). The `UNIQUE` constraint on `name` prevents duplicate segment entries. This table doubles as the classification axis for both transactions and clients, replacing free-text fields that previously allowed inconsistent labeling.

**`cost_centers`** stores cost allocation centers used to track where expenses occur within the organization, independent of the business segment.

**`projects`** represents specific client engagements or internal initiatives. Each project is linked to a segment via `segment_id` (NOT NULL with a FOREIGN KEY) because in Intezia's operations, every project belongs to exactly one segment. The `status` field is constrained to `Active`, `Closed`, or `Suspended`.

**`transactions`** is the central table of the system, implementing double-entry bookkeeping. Every financial event produces exactly one row with a debit account (`debit_account_id`) and a credit account (`credit_account_id`), both referencing `accounts`. The dual-currency design stores the transaction in USD at the parallel rate (primary) and optionally at the BCV rate, reflecting Venezuela's two-tier exchange rate system. The `type` field (`Collection`, `Payment`, `Expense`, `Payroll`, `Subscription`, `Transfer`, `Other`) drives the trigger system. The `has_invoice` flag (0 or 1) tells triggers whether to populate invoice placeholder fields in downstream tables. The `subscription_id` foreign key allows subscription payment transactions to directly identify which subscription to update.

**`clients`** stores client information. The `segment_id` foreign key replaces the previous free-text `business_unit` field, ensuring clients are consistently associated with a valid operating segment.

**`receivables`** records each collection event per client engagement. Invoice fields (`invoice_number`, `invoice_taxable_base`, `invoice_iva`, `invoice_iva_retention`, `invoice_islr_retention`, `invoice_net_payment`) are embedded directly rather than normalized into a separate invoices table, because in practice each receivable corresponds to exactly one invoice. Fields default to NULL and are either populated by the trigger (as placeholders) or updated manually once the real invoice is received.

**`suppliers`** stores vendors and consultants. The `type` constraint (`Consultant` or `Supplier`) enables downstream filtering for parafiscal reporting, since consultants and suppliers are treated differently under Venezuelan tax law.

**`payables`** mirrors the structure of `receivables` for the accounts payable side, with the same embedded invoice fields. The `due_date` field is NOT NULL because payables without a due date cannot be properly monitored or prioritized.

**`expenses`** captures all general expenses that do not correspond to a formal supplier payable — such as utilities, services, and legal fees. The `category` field is constrained to seven values to ensure consistent classification. Invoice fields follow the same embedded pattern as `receivables` and `payables`.

**`employees`** stores full personal and organizational data. The separation of `first_name`, `second_name`, `first_last_name`, and `second_last_name` reflects Venezuelan naming conventions where both surnames carry legal significance. The `id_number` (cédula de identidad) is `UNIQUE` to prevent duplicate employee records.

**`payroll`** stores the monthly compensation breakdown per employee. The design deliberately separates `base_salary` (taxable, forms the parafiscal base for IVSS, FAOV, and INCES contributions) from `cestaticket` and `bono_guerra` (non-salary components legally excluded from the parafiscal base under Venezuelan labor law). This separation is not cosmetic — it directly affects payroll tax calculations and audit defensibility. The `transaction_id` is nullable and populated by trigger after the corresponding transaction is posted.

**`payroll_advances`** tracks partial payments and advances separately from the main payroll cycle, allowing deduction tracking across periods.

**`bank_accounts`** stores the company's bank accounts used for disbursements, with `currency` constrained to `USD` or `VES`.

**`subscriptions`** tracks recurring software and service subscriptions independently from general expenses because they have unique properties — a renewal cycle, a next payment date that advances automatically, and a status that persists across periods. The `category` field enables cost analysis by subscription type. Bank account information is intentionally not stored here; it is resolved via the linked transaction, keeping the table focused on subscription metadata rather than payment mechanics.

### Relationships

The entity relationship diagram is included below.

![Intezia Financial System ERD](diagram.png)

The central relationship in the system is between `transactions` and all operational tables. Every financial event enters through `transactions` and propagates outward via triggers. `transactions` references `accounts` twice (debit and credit) using aliased joins, `segments`, `projects`, `cost_centers`, and optionally `subscriptions`.

`projects` connects to `segments` (many projects belong to one segment), to `receivables` (one project can have multiple collection records), and to `payables` (one project can have multiple payable records).

`clients` connects to `segments` (each client belongs to one segment) and to `receivables` (one client can have many receivables over time).

`suppliers` connects to `payables` (one supplier can have many outstanding payables).

`employees` connects to `payroll` (one employee has one payroll record per period) and to `payroll_advances` (one employee can have multiple advances).

`subscriptions` connects to `transactions` via `subscription_id`, allowing the trigger to identify which subscription to update when a payment is posted.

## Optimizations

**Indexes** were created on the columns most frequently used in `WHERE` clauses and `JOIN` conditions across the typical queries this system will run:

- `idx_transactions_date`, `idx_transactions_project`, `idx_transactions_segment`, `idx_transactions_type` — transactions are the most-queried table; filtering by date range, project, segment, and type are the four most common access patterns.
- `idx_receivables_status`, `idx_receivables_client`, `idx_receivables_project` — the accounts receivable workflow requires frequent filtering by collection status and lookups by client and project.
- `idx_payables_status`, `idx_payables_due_date`, `idx_payables_supplier` — payment prioritization depends on sorting by due date and filtering by status; supplier lookups support vendor reporting.
- `idx_expenses_status`, `idx_expenses_category`, `idx_expenses_date` — expense analysis by category and period are the primary reporting axes.
- `idx_payroll_employee`, `idx_payroll_period` — payroll queries almost always filter by period or look up a specific employee's history.
- `idx_subscriptions_status`, `idx_subscriptions_renewal` — subscription monitoring requires filtering active subscriptions and sorting by upcoming renewal date.

No views were created because the reporting layer for this system is Looker Studio connected to Google Sheets. The queries in `queries.sql` serve as the analytical layer and are intended to be run directly or adapted into the reporting pipeline.

**Triggers** implement the automation layer that connects the transaction ledger to all downstream tables:

- `create_receivable_on_collection` — fires on `Collection` transactions, creating a receivable record automatically and populating invoice placeholder fields if `has_invoice = 1`. This eliminates the need to manually enter the same data in two places.
- `update_payable_on_payment` — fires on `Payment` transactions, marking the oldest pending payable for the relevant project as `Paid` and updating invoice fields if applicable.
- `create_expense_on_transaction` — fires on `Expense` transactions, creating an expense record with category defaulting to `Other` for manual update.
- `update_payroll_on_transaction` — fires on `Payroll` transactions, linking the transaction to all unlinked payroll records for the matching period (`YYYY-MM`).
- `update_subscription_on_payment` — fires on `Subscription` transactions with a valid `subscription_id`, updating `last_payment_date` and advancing `next_renewal_date` by the appropriate interval based on the subscription's `renewal_cycle`.

## Limitations

**Dual-currency complexity:** The system stores both parallel and BCV exchange rates but does not automatically calculate foreign exchange gains or losses when rates change between the transaction date and the reporting date. Exchange rate variances must be recorded as manual adjustment transactions.

**Single invoice per receivable/payable:** The embedded invoice design assumes a one-to-one relationship between a receivable (or payable) and an invoice. Edge cases where a single collection covers multiple invoices, or a single invoice is split across multiple collections, cannot be represented without workarounds.

**Trigger-based automation is append-only:** The triggers fire on `INSERT` into `transactions`. If a transaction is voided after the downstream record was already created (e.g., a receivable was created by the trigger and then the transaction is voided), the downstream record is not automatically reversed. A compensating entry must be made manually.

**No time-based overdue detection:** SQLite does not support scheduled or time-based triggers. Overdue status for receivables and payables cannot be updated automatically as dates pass — it must be detected at query time using `date('now')` comparisons, as shown in `queries.sql`.

**Payroll trigger matches by period only:** The payroll trigger links a transaction to all unlinked payroll records for the matching period. If multiple payroll transactions are posted for the same period (e.g., a regular payroll and a bonus run), the trigger assigns the second transaction to any remaining unlinked records — which may not be the intended behavior. This edge case requires manual review.

**No budget or forecast layer:** The database records actuals only. Budget targets, variance analysis, and forecasting must be handled in a separate tool (currently Looker Studio with Google Sheets as the source).

**Venezuelan regulatory filings:** While the data needed for IVSS, FAOV, INCES, and SENIAT declarations is stored in the database, the system does not generate the formatted reports required by each regulatory body. This remains a manual step.