-- ============================================================
-- INTEZIA FINANCIAL MANAGEMENT SYSTEM
-- queries.sql
-- ============================================================

-- ============================================================
-- MODULE 1: CHART OF ACCOUNTS
-- ============================================================

-- Insert a new account
INSERT INTO accounts (id, name, type)
VALUES (10001, 'Banco Mercantil USD', 'Asset');

-- List all accounts by type
SELECT id, name, type
FROM accounts
ORDER BY type, id;

-- ============================================================
-- MODULE 2: TRANSACTIONS
-- ============================================================

-- Insert a new segment
INSERT INTO segments (name) VALUES ('Talleres Corporativos');

-- Insert a new project linked to a segment
INSERT INTO projects (name, segment_id, status)
VALUES ('Taller BNC Mayo 2025', 1, 'Active');

-- Insert a standard transaction (e.g., collection from client)
INSERT INTO transactions (
    date, description,
    debit_account_id, credit_account_id,
    amount_usd, exchange_rate_parallel, amount_ves,
    exchange_rate_bcv, amount_usd_bcv,
    project_id, segment_id,
    status, type, has_invoice
)
VALUES (
    '2025-05-15', 'Cobro Taller BNC — Cuota 1',
    10001, 40002,
    1500.00, 55.20, 82800.00,
    50.10, 1500.00,
    1, 1,
    'Posted', 'Collection', 1
);

-- View all posted transactions in a date range
SELECT
    t.id,
    t.date,
    t.description,
    a_d.name AS debit_account,
    a_c.name AS credit_account,
    t.amount_usd,
    t.exchange_rate_parallel,
    t.amount_ves,
    t.type,
    t.status
FROM transactions t
JOIN accounts a_d ON t.debit_account_id = a_d.id
JOIN accounts a_c ON t.credit_account_id = a_c.id
WHERE t.status = 'Posted'
AND t.date BETWEEN '2025-01-01' AND '2025-12-31'
ORDER BY t.date;

-- View transactions by segment
SELECT
    t.id, t.date, t.description, t.amount_usd, t.type,
    s.name AS segment
FROM transactions t
JOIN segments s ON t.segment_id = s.id
WHERE s.name = 'Talleres Corporativos'
ORDER BY t.date DESC;

-- Income statement: total revenue and expenses by account type
SELECT
    a.type,
    a.name AS account,
    SUM(t.amount_usd) AS total_usd
FROM transactions t
JOIN accounts a ON t.debit_account_id = a.id
WHERE t.status = 'Posted'
AND t.date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY a.type, a.name
ORDER BY a.type, total_usd DESC;

-- Void a transaction (never delete — always void)
UPDATE transactions
SET status = 'Voided'
WHERE id = 1;

-- ============================================================
-- MODULE 3: ACCOUNTS RECEIVABLE (CxC)
-- ============================================================

-- Insert a new client
INSERT INTO clients (name, country, segment_id)
VALUES ('Banco Nacional de Crédito', 'Venezuela', 1);

-- View all pending receivables with client and project detail
SELECT
    r.id,
    r.date,
    c.name AS client,
    p.name AS project,
    r.description,
    r.amount_usd,
    r.milestone_date,
    r.status,
    r.invoice_number
FROM receivables r
JOIN clients c ON r.client_id = c.id
JOIN projects p ON r.project_id = p.id
WHERE r.status IN ('Pending', 'Overdue')
ORDER BY r.milestone_date ASC;

-- View overdue receivables (past milestone date and still pending)
SELECT
    r.id,
    c.name AS client,
    r.amount_usd,
    r.milestone_date,
    CAST(julianday('now') - julianday(r.milestone_date) AS INTEGER) AS days_overdue
FROM receivables r
JOIN clients c ON r.client_id = c.id
WHERE r.status = 'Pending'
AND r.milestone_date < date('now')
ORDER BY days_overdue DESC;

-- Update invoice details after receiving the real invoice number
UPDATE receivables
SET
    invoice_number = 'FAC-2025-0042',
    invoice_taxable_base = 1293.10,
    invoice_iva = 206.90,
    invoice_iva_retention = 103.45,
    invoice_islr_retention = 25.86,
    invoice_net_payment = 1371.59
WHERE id = 1;

-- Total receivables by segment
SELECT
    s.name AS segment,
    COUNT(r.id) AS total_invoices,
    SUM(r.amount_usd) AS total_usd,
    SUM(CASE WHEN r.status = 'Collected' THEN r.amount_usd ELSE 0 END) AS collected_usd,
    SUM(CASE WHEN r.status IN ('Pending', 'Overdue') THEN r.amount_usd ELSE 0 END) AS pending_usd
FROM receivables r
JOIN clients c ON r.client_id = c.id
JOIN segments s ON c.segment_id = s.id
GROUP BY s.name
ORDER BY pending_usd DESC;

-- ============================================================
-- MODULE 4: ACCOUNTS PAYABLE (CxP)
-- ============================================================

-- Insert a new supplier
INSERT INTO suppliers (name, type, country)
VALUES ('Juan Figuera', 'Consultant', 'Venezuela');

-- Insert a new payable (consultant fee)
INSERT INTO payables (
    date, supplier_id, project_id,
    description, amount_usd, currency,
    due_date, status
)
VALUES (
    '2025-05-15', 1, 1,
    'Honorarios consultoría — Taller BNC Mayo 2025',
    300.00, 'USD',
    '2025-05-30', 'Pending'
);

-- View all pending payables sorted by due date
SELECT
    p.id,
    p.date,
    s.name AS supplier,
    pr.name AS project,
    p.description,
    p.amount_usd,
    p.due_date,
    p.status,
    CAST(julianday(p.due_date) - julianday('now') AS INTEGER) AS days_until_due
FROM payables p
JOIN suppliers s ON p.supplier_id = s.id
LEFT JOIN projects pr ON p.project_id = pr.id
WHERE p.status = 'Pending'
ORDER BY p.due_date ASC;

-- Update invoice details on a payable after receiving the invoice
UPDATE payables
SET
    invoice_number = 'FAC-2025-0099',
    invoice_taxable_base = 258.62,
    invoice_iva = 41.38,
    invoice_iva_retention = 20.69,
    invoice_islr_retention = 7.76,
    invoice_net_payment = 312.93
WHERE id = 1;

-- ============================================================
-- MODULE 5: EXPENSES
-- ============================================================

-- View all expenses by category in a period
SELECT
    e.id,
    e.date,
    e.description,
    e.category,
    e.amount_usd,
    e.status,
    e.invoice_number,
    s.name AS segment
FROM expenses e
LEFT JOIN segments s ON e.segment_id = s.id
WHERE e.date BETWEEN '2025-01-01' AND '2025-12-31'
ORDER BY e.category, e.date;

-- Total expenses by category
SELECT
    category,
    COUNT(*) AS total_records,
    SUM(amount_usd) AS total_usd
FROM expenses
WHERE date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY category
ORDER BY total_usd DESC;

-- Update expense category after automatic creation by trigger
UPDATE expenses
SET category = 'Services'
WHERE id = 1;

-- ============================================================
-- MODULE 6: PAYROLL
-- ============================================================

-- Insert a new employee
INSERT INTO employees (
    first_name, second_name,
    first_last_name, second_last_name,
    id_number, position, department,
    hire_date, birth_date, status
)
VALUES (
    'Andrés', 'José',
    'Jiménez', 'Pérez',
    'V-28000000', 'Director de Tesorería y Finanzas', 'Finanzas',
    '2024-01-15', '2001-03-10', 'Active'
);

-- Insert monthly payroll record for an employee
INSERT INTO payroll (
    employee_id, period,
    base_salary, cestaticket, bono_guerra,
    bonuses, deductions, net_payment
)
VALUES (
    1, '2025-05',
    500.00, 130.00, 80.00,
    0.00, 0.00, 710.00
);

-- View full payroll breakdown for a period
SELECT
    e.first_name || ' ' || e.first_last_name AS employee,
    e.position,
    p.period,
    p.base_salary,
    p.cestaticket,
    p.bono_guerra,
    p.bonuses,
    p.deductions,
    p.net_payment,
    p.transaction_id
FROM payroll p
JOIN employees e ON p.employee_id = e.id
WHERE p.period = '2025-05'
ORDER BY e.first_last_name;

-- Total payroll cost by component for a period
SELECT
    p.period,
    SUM(p.base_salary) AS total_salary,
    SUM(p.cestaticket) AS total_cestaticket,
    SUM(p.bono_guerra) AS total_bono_guerra,
    SUM(p.bonuses) AS total_bonuses,
    SUM(p.deductions) AS total_deductions,
    SUM(p.net_payment) AS total_net,
    -- Parafiscal base: salary only (cestaticket and BGE are excluded)
    SUM(p.base_salary) AS parafiscal_base
FROM payroll p
WHERE p.period = '2025-05'
GROUP BY p.period;

-- View active employees
SELECT
    id,
    first_name || ' ' || first_last_name AS full_name,
    id_number,
    position,
    department,
    hire_date,
    status
FROM employees
WHERE status = 'Active'
ORDER BY first_last_name;

-- Insert a payroll advance
INSERT INTO payroll_advances (employee_id, date, amount, currency, description, status)
VALUES (1, '2025-05-10', 200.00, 'USD', 'Anticipo quincena mayo 2025', 'Pending');

-- Mark advance as deducted once processed
UPDATE payroll_advances
SET status = 'Deducted'
WHERE id = 1;

-- ============================================================
-- MODULE 7: SUBSCRIPTIONS
-- ============================================================

-- Insert a new subscription
INSERT INTO subscriptions (
    name, provider, plan, cost, currency,
    renewal_cycle, next_renewal_date, status, category
)
VALUES (
    'Claude Pro', 'Anthropic', 'Pro',
    20.00, 'USD',
    'Monthly', '2025-06-01', 'Active', 'Software'
);

-- View all active subscriptions with upcoming renewals
SELECT
    s.id,
    s.name,
    s.provider,
    s.plan,
    s.cost,
    s.currency,
    s.renewal_cycle,
    s.last_payment_date,
    s.next_renewal_date,
    s.category,
    CAST(julianday(s.next_renewal_date) - julianday('now') AS INTEGER) AS days_until_renewal
FROM subscriptions s
WHERE s.status = 'Active'
ORDER BY s.next_renewal_date ASC;

-- Monthly subscription cost summary
SELECT
    category,
    COUNT(*) AS total_subscriptions,
    SUM(CASE renewal_cycle
        WHEN 'Monthly'   THEN cost
        WHEN 'Quarterly' THEN cost / 3.0
        WHEN 'Biannual'  THEN cost / 6.0
        WHEN 'Annual'    THEN cost / 12.0
    END) AS monthly_equivalent_usd
FROM subscriptions
WHERE status = 'Active'
GROUP BY category
ORDER BY monthly_equivalent_usd DESC;

-- Cancel a subscription
UPDATE subscriptions
SET status = 'Cancelled'
WHERE id = 1;

-- ============================================================
-- CROSS-MODULE ANALYTICAL QUERIES
-- ============================================================

-- Monthly P&L summary: revenue vs expenses vs payroll
SELECT
    strftime('%Y-%m', t.date) AS period,
    SUM(CASE WHEN a.type = 'Revenue' THEN t.amount_usd ELSE 0 END) AS revenue,
    SUM(CASE WHEN a.type = 'Expense' THEN t.amount_usd ELSE 0 END) AS expenses,
    SUM(CASE WHEN t.type = 'Payroll' THEN t.amount_usd ELSE 0 END) AS payroll,
    SUM(CASE WHEN a.type = 'Revenue' THEN t.amount_usd ELSE 0 END)
    - SUM(CASE WHEN a.type = 'Expense' THEN t.amount_usd ELSE 0 END)
    - SUM(CASE WHEN t.type = 'Payroll' THEN t.amount_usd ELSE 0 END) AS net_result
FROM transactions t
JOIN accounts a ON t.debit_account_id = a.id
WHERE t.status = 'Posted'
GROUP BY period
ORDER BY period DESC;

-- Revenue by segment for a given year
SELECT
    s.name AS segment,
    SUM(t.amount_usd) AS total_revenue_usd
FROM transactions t
JOIN segments s ON t.segment_id = s.id
JOIN accounts a ON t.debit_account_id = a.id
WHERE a.type = 'Revenue'
AND t.status = 'Posted'
AND strftime('%Y', t.date) = '2025'
GROUP BY s.name
ORDER BY total_revenue_usd DESC;

-- Cash flow: current balance by bank account
SELECT
    a.id,
    a.name AS account,
    SUM(CASE WHEN t.debit_account_id = a.id THEN t.amount_usd ELSE 0 END)
    - SUM(CASE WHEN t.credit_account_id = a.id THEN t.amount_usd ELSE 0 END) AS balance_usd
FROM accounts a
JOIN transactions t ON (t.debit_account_id = a.id OR t.credit_account_id = a.id)
WHERE a.type = 'Asset'
AND t.status = 'Posted'
GROUP BY a.id, a.name
ORDER BY balance_usd DESC;

-- Upcoming cash obligations in the next 30 days
SELECT 'Payable' AS type, p.description, p.amount_usd, p.due_date, s.name AS counterparty
FROM payables p
JOIN suppliers s ON p.supplier_id = s.id
WHERE p.status = 'Pending'
AND p.due_date BETWEEN date('now') AND date('now', '+30 days')
UNION ALL
SELECT 'Subscription' AS type, sub.name, sub.cost, sub.next_renewal_date, sub.provider
FROM subscriptions sub
WHERE sub.status = 'Active'
AND sub.next_renewal_date BETWEEN date('now') AND date('now', '+30 days')
ORDER BY due_date ASC;