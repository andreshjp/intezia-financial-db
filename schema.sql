-- ============================================================
-- INTEZIA FINANCIAL MANAGEMENT SYSTEM
-- schema.sql
-- ============================================================

-- ============================================================
-- MODULE 1: CHART OF ACCOUNTS
-- ============================================================

-- Stores the company's chart of accounts
-- Note: id serves as the account code; no separate code column needed
CREATE TABLE accounts (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    type TEXT NOT NULL CHECK(type IN ('Asset', 'Liability', 'Equity', 'Revenue', 'Expense'))
);

-- ============================================================
-- MODULE 2: TRANSACTIONS
-- ============================================================

-- Business segments and operating lines (e.g., Talleres Corporativos, IA TechDay)
CREATE TABLE segments (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Cost centers for expense allocation
CREATE TABLE cost_centers (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Business projects, each linked to a segment
CREATE TABLE projects (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    segment_id INTEGER NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('Active', 'Closed', 'Suspended')),
    FOREIGN KEY (segment_id) REFERENCES segments(id)
);

-- Core financial ledger using double-entry bookkeeping
-- Note: id auto-increments and serves as the transaction number
CREATE TABLE transactions (
    id INTEGER PRIMARY KEY,
    date NUMERIC NOT NULL,
    description TEXT NOT NULL,
    debit_account_id INTEGER NOT NULL,
    credit_account_id INTEGER NOT NULL,
    amount_usd NUMERIC NOT NULL,
    exchange_rate_parallel NUMERIC NOT NULL,
    amount_ves NUMERIC NOT NULL,
    exchange_rate_bcv NUMERIC,
    amount_usd_bcv NUMERIC,
    project_id INTEGER,
    cost_center_id INTEGER,
    segment_id INTEGER,
    subscription_id INTEGER,
    status TEXT NOT NULL CHECK(status IN ('Posted', 'Draft', 'Voided')),
    type TEXT CHECK(type IN (
        'Payroll',
        'Collection',
        'Payment',
        'Subscription',
        'Expense',
        'Transfer',
        'Other'
    )),
    has_invoice INTEGER NOT NULL DEFAULT 0 CHECK(has_invoice IN (0, 1)),
    FOREIGN KEY (debit_account_id) REFERENCES accounts(id),
    FOREIGN KEY (credit_account_id) REFERENCES accounts(id),
    FOREIGN KEY (project_id) REFERENCES projects(id),
    FOREIGN KEY (cost_center_id) REFERENCES cost_centers(id),
    FOREIGN KEY (segment_id) REFERENCES segments(id),
    FOREIGN KEY (subscription_id) REFERENCES subscriptions(id)
);

-- ============================================================
-- MODULE 3: ACCOUNTS RECEIVABLE (CxC)
-- ============================================================

-- Clients, linked to a segment instead of a free-text business unit
CREATE TABLE clients (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    country TEXT NOT NULL,
    segment_id INTEGER NOT NULL,
    FOREIGN KEY (segment_id) REFERENCES segments(id)
);

-- Receivable records per client engagement, with invoice fields embedded
CREATE TABLE receivables (
    id INTEGER PRIMARY KEY,
    date NUMERIC NOT NULL,
    client_id INTEGER NOT NULL,
    project_id INTEGER NOT NULL,
    description TEXT NOT NULL,
    amount_usd NUMERIC NOT NULL,
    milestone_date NUMERIC,
    status TEXT NOT NULL CHECK(status IN ('Pending', 'Collected', 'Overdue', 'In Collection')),
    transaction_id INTEGER,
    -- Invoice fields (populated automatically by trigger when has_invoice = 1)
    invoice_number TEXT,
    invoice_taxable_base NUMERIC,
    invoice_iva NUMERIC DEFAULT 0,
    invoice_iva_retention NUMERIC DEFAULT 0,
    invoice_islr_retention NUMERIC DEFAULT 0,
    invoice_net_payment NUMERIC,
    FOREIGN KEY (client_id) REFERENCES clients(id),
    FOREIGN KEY (project_id) REFERENCES projects(id),
    FOREIGN KEY (transaction_id) REFERENCES transactions(id)
);

-- ============================================================
-- MODULE 4: ACCOUNTS PAYABLE (CxP)
-- ============================================================

-- Suppliers and consultants
CREATE TABLE suppliers (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    type TEXT NOT NULL CHECK(type IN ('Consultant', 'Supplier')),
    contact TEXT,
    country TEXT
);

-- Payable records, with invoice fields embedded
CREATE TABLE payables (
    id INTEGER PRIMARY KEY,
    date NUMERIC NOT NULL,
    supplier_id INTEGER NOT NULL,
    project_id INTEGER,
    description TEXT NOT NULL,
    amount_usd NUMERIC NOT NULL,
    currency TEXT NOT NULL CHECK(currency IN ('USD', 'VES')),
    due_date NUMERIC NOT NULL,
    payment_date NUMERIC,
    status TEXT NOT NULL CHECK(status IN ('Pending', 'Paid', 'Overdue')),
    payment_method TEXT CHECK(payment_method IN (
        'Bank Transfer',
        'Cash',
        'Zelle',
        'Mobile Payment'
    )),
    transaction_id INTEGER,
    -- Invoice fields (populated automatically by trigger when has_invoice = 1)
    invoice_number TEXT,
    invoice_taxable_base NUMERIC,
    invoice_iva NUMERIC DEFAULT 0,
    invoice_iva_retention NUMERIC DEFAULT 0,
    invoice_islr_retention NUMERIC DEFAULT 0,
    invoice_net_payment NUMERIC,
    FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
    FOREIGN KEY (project_id) REFERENCES projects(id),
    FOREIGN KEY (transaction_id) REFERENCES transactions(id)
);

-- ============================================================
-- MODULE 5: EXPENSES
-- ============================================================

-- General expenses not captured in payables (services, operational costs, etc.)
-- Subscriptions are excluded — they have their own dedicated table
CREATE TABLE expenses (
    id INTEGER PRIMARY KEY,
    date NUMERIC NOT NULL,
    description TEXT NOT NULL,
    amount_usd NUMERIC NOT NULL,
    currency TEXT NOT NULL CHECK(currency IN ('USD', 'VES')),
    category TEXT NOT NULL CHECK(category IN (
        'Services',
        'Utilities',
        'Marketing',
        'Operations',
        'Legal',
        'Accounting',
        'Other'
    )),
    segment_id INTEGER,
    project_id INTEGER,
    cost_center_id INTEGER,
    status TEXT NOT NULL CHECK(status IN ('Pending', 'Paid')),
    transaction_id INTEGER,
    -- Invoice fields (populated automatically by trigger when has_invoice = 1)
    invoice_number TEXT,
    invoice_taxable_base NUMERIC,
    invoice_iva NUMERIC DEFAULT 0,
    invoice_iva_retention NUMERIC DEFAULT 0,
    invoice_islr_retention NUMERIC DEFAULT 0,
    invoice_net_payment NUMERIC,
    FOREIGN KEY (segment_id) REFERENCES segments(id),
    FOREIGN KEY (project_id) REFERENCES projects(id),
    FOREIGN KEY (cost_center_id) REFERENCES cost_centers(id),
    FOREIGN KEY (transaction_id) REFERENCES transactions(id)
);

-- ============================================================
-- MODULE 6: PAYROLL
-- ============================================================

-- Employees with full personal and organizational detail
CREATE TABLE employees (
    id INTEGER PRIMARY KEY,
    first_name TEXT NOT NULL,
    second_name TEXT,
    first_last_name TEXT NOT NULL,
    second_last_name TEXT,
    id_number TEXT NOT NULL UNIQUE,  -- Cédula de identidad
    position TEXT NOT NULL,
    department TEXT,
    hire_date NUMERIC NOT NULL,
    birth_date NUMERIC,
    status TEXT NOT NULL CHECK(status IN ('Active', 'Inactive', 'Terminated'))
);

-- Monthly payroll breakdown per employee
-- The transaction stores the total payment; this table stores the detail
CREATE TABLE payroll (
    id INTEGER PRIMARY KEY,
    employee_id INTEGER NOT NULL,
    period TEXT NOT NULL,           -- e.g., '2025-05'
    -- Salary components (taxable base for parafiscales)
    base_salary NUMERIC NOT NULL,
    -- Non-salary components (excluded from parafiscal base)
    cestaticket NUMERIC NOT NULL DEFAULT 0,
    bono_guerra NUMERIC NOT NULL DEFAULT 0,
    -- Additional bonuses
    bonuses NUMERIC NOT NULL DEFAULT 0,
    -- Deductions
    deductions NUMERIC NOT NULL DEFAULT 0,
    -- Net payment
    net_payment NUMERIC NOT NULL,
    -- Linked transaction (populated by trigger)
    transaction_id INTEGER,
    FOREIGN KEY (employee_id) REFERENCES employees(id),
    FOREIGN KEY (transaction_id) REFERENCES transactions(id)
);

-- Payroll advances and partial payments
CREATE TABLE payroll_advances (
    id INTEGER PRIMARY KEY,
    employee_id INTEGER NOT NULL,
    date NUMERIC NOT NULL,
    amount NUMERIC NOT NULL,
    currency TEXT NOT NULL CHECK(currency IN ('USD', 'VES')),
    description TEXT,
    status TEXT NOT NULL CHECK(status IN ('Pending', 'Deducted', 'Cancelled')),
    transaction_id INTEGER,
    FOREIGN KEY (employee_id) REFERENCES employees(id),
    FOREIGN KEY (transaction_id) REFERENCES transactions(id)
);

-- ============================================================
-- MODULE 7: SUBSCRIPTIONS
-- ============================================================

-- Recurring subscriptions tracked independently from general expenses
CREATE TABLE subscriptions (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    provider TEXT NOT NULL,
    plan TEXT,
    cost NUMERIC NOT NULL,
    currency TEXT NOT NULL CHECK(currency IN ('USD', 'VES')),
    renewal_cycle TEXT NOT NULL CHECK(renewal_cycle IN (
        'Monthly',
        'Quarterly',
        'Biannual',
        'Annual'
    )),
    last_payment_date NUMERIC,
    next_renewal_date NUMERIC NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('Active', 'Cancelled', 'Paused')),
    category TEXT NOT NULL CHECK(category IN (
        'Software',
        'Infrastructure',
        'Marketing',
        'Operations',
        'Finance',
        'Other'
    ))
    -- Note: bank account is resolved via the linked transaction, not stored here
);

-- ============================================================
-- INDEXES
-- ============================================================

-- Transactions: most frequent filter axes
CREATE INDEX idx_transactions_date ON transactions(date);
CREATE INDEX idx_transactions_project ON transactions(project_id);
CREATE INDEX idx_transactions_segment ON transactions(segment_id);
CREATE INDEX idx_transactions_type ON transactions(type);

-- Receivables
CREATE INDEX idx_receivables_status ON receivables(status);
CREATE INDEX idx_receivables_client ON receivables(client_id);
CREATE INDEX idx_receivables_project ON receivables(project_id);

-- Payables
CREATE INDEX idx_payables_status ON payables(status);
CREATE INDEX idx_payables_due_date ON payables(due_date);
CREATE INDEX idx_payables_supplier ON payables(supplier_id);

-- Expenses
CREATE INDEX idx_expenses_status ON expenses(status);
CREATE INDEX idx_expenses_category ON expenses(category);
CREATE INDEX idx_expenses_date ON expenses(date);

-- Payroll
CREATE INDEX idx_payroll_employee ON payroll(employee_id);
CREATE INDEX idx_payroll_period ON payroll(period);

-- Subscriptions
CREATE INDEX idx_subscriptions_status ON subscriptions(status);
CREATE INDEX idx_subscriptions_renewal ON subscriptions(next_renewal_date);

-- ============================================================
-- TRIGGERS
-- ============================================================

-- TRIGGER 1: When a Collection transaction is posted,
-- automatically create a receivable record with invoice placeholder if needed
CREATE TRIGGER create_receivable_on_collection
AFTER INSERT ON transactions
FOR EACH ROW
WHEN NEW.type = 'Collection' AND NEW.status = 'Posted' AND NEW.project_id IS NOT NULL
BEGIN
    INSERT INTO receivables (
        date,
        client_id,
        project_id,
        description,
        amount_usd,
        status,
        transaction_id,
        invoice_number,
        invoice_taxable_base,
        invoice_net_payment
    )
    SELECT
        NEW.date,
        clients.id,
        NEW.project_id,
        NEW.description,
        NEW.amount_usd,
        'Collected',
        NEW.id,
        CASE WHEN NEW.has_invoice = 1 THEN 'PENDING-' || NEW.id ELSE NULL END,
        CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE NULL END,
        CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE NULL END
    FROM clients
    WHERE clients.segment_id = NEW.segment_id
    LIMIT 1;
END;

-- TRIGGER 2: When a Payment transaction is posted,
-- automatically mark the oldest pending payable for that project as Paid
CREATE TRIGGER update_payable_on_payment
AFTER INSERT ON transactions
FOR EACH ROW
WHEN NEW.type = 'Payment' AND NEW.status = 'Posted' AND NEW.project_id IS NOT NULL
BEGIN
    UPDATE payables
    SET status = 'Paid',
        payment_date = NEW.date,
        transaction_id = NEW.id,
        invoice_number = CASE WHEN NEW.has_invoice = 1 THEN 'PENDING-' || NEW.id ELSE invoice_number END,
        invoice_taxable_base = CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE invoice_taxable_base END,
        invoice_net_payment = CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE invoice_net_payment END
    WHERE project_id = NEW.project_id
    AND status = 'Pending'
    AND id = (
        SELECT id FROM payables
        WHERE project_id = NEW.project_id
        AND status = 'Pending'
        ORDER BY due_date ASC
        LIMIT 1
    );
END;

-- TRIGGER 3: When an Expense transaction is posted,
-- automatically create an expense record
CREATE TRIGGER create_expense_on_transaction
AFTER INSERT ON transactions
FOR EACH ROW
WHEN NEW.type = 'Expense' AND NEW.status = 'Posted'
BEGIN
    INSERT INTO expenses (
        date,
        description,
        amount_usd,
        currency,
        category,
        segment_id,
        project_id,
        cost_center_id,
        status,
        transaction_id,
        invoice_number,
        invoice_taxable_base,
        invoice_net_payment
    )
    VALUES (
        NEW.date,
        NEW.description,
        NEW.amount_usd,
        'USD',
        'Other',   -- to be updated manually with the correct category
        NEW.segment_id,
        NEW.project_id,
        NEW.cost_center_id,
        'Paid',
        NEW.id,
        CASE WHEN NEW.has_invoice = 1 THEN 'PENDING-' || NEW.id ELSE NULL END,
        CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE NULL END,
        CASE WHEN NEW.has_invoice = 1 THEN NEW.amount_usd ELSE NULL END
    );
END;

-- TRIGGER 4: When a Payroll transaction is posted,
-- automatically link it to the unlinked payroll records for that period
CREATE TRIGGER update_payroll_on_transaction
AFTER INSERT ON transactions
FOR EACH ROW
WHEN NEW.type = 'Payroll' AND NEW.status = 'Posted'
BEGIN
    UPDATE payroll
    SET transaction_id = NEW.id
    WHERE transaction_id IS NULL
    AND period = strftime('%Y-%m', NEW.date);
END;

-- TRIGGER 5: When a Subscription transaction is posted,
-- automatically update last_payment_date and advance next_renewal_date
CREATE TRIGGER update_subscription_on_payment
AFTER INSERT ON transactions
FOR EACH ROW
WHEN NEW.type = 'Subscription' AND NEW.status = 'Posted' AND NEW.subscription_id IS NOT NULL
BEGIN
    UPDATE subscriptions
    SET last_payment_date = NEW.date,
        next_renewal_date = CASE renewal_cycle
            WHEN 'Monthly'   THEN date(next_renewal_date, '+1 month')
            WHEN 'Quarterly' THEN date(next_renewal_date, '+3 months')
            WHEN 'Biannual'  THEN date(next_renewal_date, '+6 months')
            WHEN 'Annual'    THEN date(next_renewal_date, '+12 months')
        END
    WHERE id = NEW.subscription_id;
END;