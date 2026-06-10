# Intezia Financial Management System

A relational database system built in SQLite to consolidate and automate the financial operations of **Intezia C.A.**, a Venezuelan company specializing in artificial intelligence education and automation.

Designed and developed as the final project for [CS50's Introduction to Databases with SQL](https://cs50.harvard.edu/sql/) — Harvard University.

---

## Overview

Before this system, Intezia's financial data lived across multiple disconnected spreadsheets: transactions, receivables, payables, payroll, and subscriptions were tracked separately with no automation between them.

This database changes that by making **transactions the single entry point** that drives all downstream tables automatically through a trigger system — eliminating redundant manual data entry and ensuring consistency across all financial modules.

---

## Key Features

- **Double-entry bookkeeping** with dual-currency support (USD at parallel rate + VES, with optional BCV rate tracking) — reflecting Venezuela's two-tier exchange rate system
- **Automated trigger system** that propagates transaction data to receivables, payables, expenses, payroll, and subscriptions without manual intervention
- **Embedded invoice fields** in receivables, payables, and expenses — including IVA, ISLR retention, and net payment as required by Venezuelan tax law
- **Payroll structure** compliant with Venezuelan labor law, separating salary (taxable parafiscal base) from non-salary components (cestaticket and bono de guerra económica)
- **Subscription tracking** with automatic renewal date advancement upon payment
- **17 indexes** optimized for the most common query patterns across all modules

---

## Database Schema

The database contains **14 tables** organized in 7 modules:

| Module | Tables |
|--------|--------|
| Chart of Accounts | `accounts` |
| Transactions | `transactions`, `segments`, `cost_centers`, `projects` |
| Accounts Receivable | `receivables`, `clients` |
| Accounts Payable | `payables`, `suppliers` |
| Expenses | `expenses` |
| Payroll | `payroll`, `payroll_advances`, `employees` |
| Subscriptions | `subscriptions` |

### Entity Relationship Diagram

![Intezia Financial System ERD](diagram.png)

---

## Trigger System

Five triggers automate data flow from `transactions` to downstream tables:

| Trigger | Fires when | Action |
|---------|-----------|--------|
| `create_receivable_on_collection` | `type = 'Collection'` | Creates receivable record with invoice placeholder |
| `update_payable_on_payment` | `type = 'Payment'` | Marks oldest pending payable as Paid |
| `create_expense_on_transaction` | `type = 'Expense'` | Creates expense record |
| `update_payroll_on_transaction` | `type = 'Payroll'` | Links transaction to payroll records for the period |
| `update_subscription_on_payment` | `type = 'Subscription'` | Advances next renewal date based on billing cycle |

---

## Files

| File | Description |
|------|-------------|
| `schema.sql` | Full database schema — `CREATE TABLE`, `CREATE INDEX`, and `CREATE TRIGGER` statements |
| `queries.sql` | Annotated set of typical `SELECT`, `INSERT`, `UPDATE` queries organized by module |
| `DESIGN.md` | Full design document — scope, entities, relationships, optimizations, and limitations |
| `diagram.png` | Entity relationship diagram |

---

## Getting Started

```bash
# Create the database from the schema
sqlite3 intezia.db < schema.sql

# Open the database
sqlite3 intezia.db

# Verify all tables were created
.tables
```

---

## Technical Stack

- **Database:** SQLite 3.51
- **Language:** SQL
- **Tools:** VS Code, DB Browser for SQLite
- **Reporting layer:** Looker Studio connected to Google Sheets (external)

---

## About

Developed by **Andrés Jiménez** — CFO at Intezia C.A., Business Economist (UNIMET), former Tax Assistant at Ernst & Young Venezuela.

This project is part of a broader effort to build a fully structured financial system for Intezia, replacing manual spreadsheet workflows with a normalized, automated database — eventually connected to a Looker Studio reporting layer.

[![GitHub](https://img.shields.io/badge/GitHub-andreshjp-181717?style=flat&logo=github)](https://github.com/andreshjp)
