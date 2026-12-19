# Projects

Projects to complement courses.

Activate the project environment before starting:

```sh
conda activate sql-learning
```

## Invoice payments and overdue balances

This project uses fictional EUR transactions to practise invoice and payment reporting. Monetary amounts are stored as integer cents; dates use the SQL `DATE` type.

- `customers`: one row per customer, with its name and sector (5 seed rows).
- `invoices`: one row per invoice issued to a customer, including its issue date, due date, and amount (20 seed rows).
- `payments`: one row per payment allocated to an invoice, including its date, amount, and reference (21 seed rows). An invoice can have multiple payments or none.

### Exercise 1: Connect, create, and load the database

Start the local server and check that it is accepting connections. 

```sh
pg_ctl -D "$HOME/postgresql/data" -l "$HOME/postgresql/server.log" -o "-h 127.0.0.1 -p 5432" start

pg_isready -h 127.0.0.1 -p 5432
```

The readiness check should report `127.0.0.1:5432 - accepting connections`. From the repository root, create the database and load the data.

```sh
# create database and tables
psql 'postgresql://postgres@127.0.0.1:5432/postgres' -v ON_ERROR_STOP=1 -f invoice_payments_overdue_balances/create_database.sql

# load data into tables
psql 'postgresql://postgres@127.0.0.1:5432/invoice_payments_overdue_balances' -v ON_ERROR_STOP=1 -f invoice_payments_overdue_balances/seed_data.sql

# open database in PostegreSQL
psql 'postgresql://postgres@127.0.0.1:5432/invoice_payments_overdue_balances'
```

The role needs permission to create databases. The creation script fails if the database already exists and must not run inside a transaction. The seed expects empty tables and is intended to run once; it also advances the identity sequences for later inserts.

Inside `psql`, inspect the database and check the loaded data:

```sql
-- list databases
\l

-- list tables within database
\dt

-- view schema in each table
\d customers
\d invoices
\d payments

-- confirm number of data entries and view data
SELECT COUNT(*) FROM customers; -- 5
SELECT COUNT(*) FROM invoices;  -- 20
SELECT COUNT(*) FROM payments;  -- 21
SELECT * FROM customers;
SELECT * FROM invoices;
SELECT * FROM payments;
```

### Exercise 2: Analyse invoices and overdue balances

Stay connected to `invoice_payments_overdue_balances` in `psql`, or reconnect using the last shell command above. Run each SQL statement below individually. They are also saved in [invoice_reporting.sql](invoice_payments_overdue_balances/invoice_reporting.sql).

The reporting date is **2026-12-12**, inclusive for invoices and payments. Two seed payments occur after this date and are excluded. Balances and totals are in cents. These queries are for PostgreSQL.

#### 1. Invoices received by each customer

Join customers to their invoices to see what each customer was issued by the reporting date.

```sql
SELECT c.customer_id, c.customer_name, i.invoice_id,
       i.invoice_date, i.due_date, i.amount_cents
FROM customers AS c
JOIN invoices AS i ON i.customer_id = c.customer_id
WHERE i.invoice_date <= DATE '2026-12-12'
ORDER BY c.customer_id, i.invoice_id;
```

#### 2. Payments received by the reporting date

Sum payments per invoice first, including only payments made by the reporting date. Joining raw payments and then summing invoice amounts would count invoices with multiple payments more than once.

```sql
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
)
SELECT customer_name, invoice_id, amount_cents, paid_cents
FROM invoice_balances
ORDER BY customer_id, invoice_id;
```

#### 3. Outstanding balance per invoice

Subtract the payment total from each invoice. A negative balance is a credit caused by overpayment.

```sql
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
)
SELECT customer_name, invoice_id, amount_cents, paid_cents, balance_cents
FROM invoice_balances
ORDER BY customer_id, invoice_id;
```

#### 4. Overdue balances

An invoice is overdue only when it has a positive balance and its due date is before the reporting date. An invoice due on the reporting date is not overdue.

```sql
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
)
SELECT customer_name, invoice_id, due_date, balance_cents,
       DATE '2026-12-12' - due_date AS days_overdue
FROM invoice_balances
WHERE balance_cents > 0 AND due_date < DATE '2026-12-12'
ORDER BY days_overdue DESC, invoice_id;
```

#### 5. Overdue balances by age band

Group positive overdue balances by the number of days since the due date. Empty bands show zero.

```sql
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
), overdue AS (
    SELECT balance_cents, DATE '2026-12-12' - due_date AS days_overdue
    FROM invoice_balances
    WHERE balance_cents > 0 AND due_date < DATE '2026-12-12'
), bands (label, min_days, max_days, sort_order) AS (
    VALUES ('1–30 days', 1, 30, 1), ('31–60 days', 31, 60, 2),
           ('Over 60 days', 61, NULL, 3)
)
SELECT b.label AS age_band, COALESCE(SUM(o.balance_cents), 0) AS overdue_cents
FROM bands AS b
LEFT JOIN overdue AS o ON o.days_overdue >= b.min_days
    AND (b.max_days IS NULL OR o.days_overdue <= b.max_days)
GROUP BY b.label, b.sort_order
ORDER BY b.sort_order;
```

#### 6. Customers with the largest overdue balances

Add each customer’s positive overdue invoice balances and show their largest individual overdue invoice. Sort from largest customer balance to smallest. Credits are retained in the invoice report but do not reduce other overdue invoices.

```sql
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
)
SELECT customer_id, customer_name, SUM(balance_cents) AS overdue_cents,
       MAX(balance_cents) AS largest_invoice_cents
FROM invoice_balances
WHERE balance_cents > 0 AND due_date < DATE '2026-12-12'
GROUP BY customer_id, customer_name
ORDER BY overdue_cents DESC, customer_id;
```

#### Create an invoice-level view

Once you have worked through the questions, create this reusable view. It contains one row per invoice issued by the fixed reporting date. `days_overdue` is zero and `age_band` is null for invoices that are not overdue. Change the date throughout the definition and recreate the view to use a different reporting date.

```sql
CREATE OR REPLACE VIEW invoice_reporting_2026_12_12 AS
WITH payments_by_invoice AS (
    SELECT invoice_id, SUM(amount_cents) AS paid_cents
    FROM payments
    WHERE payment_date <= DATE '2026-12-12'
    GROUP BY invoice_id
), invoice_balances AS (
    SELECT c.customer_id, c.customer_name, c.sector,
           i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM invoices AS i
    JOIN customers AS c ON c.customer_id = i.customer_id
    LEFT JOIN payments_by_invoice AS p ON p.invoice_id = i.invoice_id
    WHERE i.invoice_date <= DATE '2026-12-12'
)
SELECT customer_id, customer_name, sector, invoice_id, invoice_date, due_date,
       amount_cents, paid_cents, balance_cents,
       CASE WHEN balance_cents > 0 AND due_date < DATE '2026-12-12'
            THEN DATE '2026-12-12' - due_date ELSE 0 END AS days_overdue,
       CASE WHEN balance_cents <= 0 OR due_date >= DATE '2026-12-12' THEN NULL
            WHEN DATE '2026-12-12' - due_date <= 30 THEN '1–30 days'
            WHEN DATE '2026-12-12' - due_date <= 60 THEN '31–60 days'
            ELSE 'Over 60 days' END AS age_band
FROM invoice_balances;
```

Inspect the result:

```sql
-- observe view in list
\dv

--inspect data
SELECT * FROM invoice_reporting_2026_12_12 ORDER BY customer_id, invoice_id;
```

Exit `psql` with `\q`. When you have finished working, stop the server from the terminal shell:

```sh
pg_ctl -D "$HOME/postgresql/data" stop
```

### Exercise 3: Export the invoice report to CSV using Python

Use Python to query the invoice-level view and save one row per invoice to a CSV file. The view must already have been created in Exercise 2, and the PostgreSQL server must be running. The view uses the fixed reporting date of 2026-12-12.

The script connects as `postgres` (admin) by default and prompts for the PostgreSQL password without displaying it. The password is not saved by the script. It writes `invoice_reporting_2026_12_12.csv` in the current directory, including column headers, ordered by customer and invoice ID. A successful export replaces an existing file of that name; a failed export leaves the existing file unchanged.

#### Create a report-only user

An administrator can create a separate PostgreSQL login that can read the view without direct access to its source tables. First connect as `postgres` to the invoice database and make sure the view from Exercise 2 exists. Enter these commands inside `psql`:

```sh
# start and confirm server is working
pg_ctl -D "$HOME/postgresql/data" -l "$HOME/postgresql/server.log" -o "-h 127.0.0.1 -p 5432" start

pg_isready -h 127.0.0.1 -p 5432

# connect to database (using admin password)
psql 'postgresql://postgres@127.0.0.1:5432/invoice_payments_overdue_balances'
```

```sql
-- Create the role with login disabled while its password is set.
CREATE ROLE "Diego" NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS NOINHERIT;

-- confirm user creation
\du

-- Enter the password twice when prompted; it is not shown on screen.
\password "Diego"
-- password set to p455w0rd

-- Enable login and grant access to the report view.
ALTER ROLE "Diego" LOGIN;
GRANT CONNECT ON DATABASE invoice_payments_overdue_balances TO "Diego";
GRANT USAGE ON SCHEMA public TO "Diego";
GRANT SELECT ON public.invoice_reporting_2026_12_12 TO "Diego";
```

PostgreSQL role names are case-sensitive when quoted, so use `Diego` exactly as shown. The view owner must retain access to its source tables, and the view must use the default owner-based permissions.

Before treating the login as report-only, check its effective privileges as an administrator. The view result should be `true`/`t`. Table privelages should be `false`/`f`.

```sql
-- confirm access to view only
SELECT has_table_privilege('Diego', 'public.invoice_reporting_2026_12_12', 'SELECT') AS can_read_view;

SELECT table_name, privilege,
       has_table_privilege('Diego', format('public.%I', table_name), privilege) AS allowed
FROM (VALUES ('customers'), ('invoices'), ('payments')) AS tables(table_name)
CROSS JOIN (VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE'),
                   ('TRUNCATE'), ('REFERENCES'), ('TRIGGER')) AS privileges(privilege)
ORDER BY table_name, privilege;
```

```sql
-- Confirm limited access for user "Diego"
-- enter database (using p455w0rd when prompted)
psql 'postgresql://Diego@127.0.0.1:5432/invoice_payments_overdue_balances'

-- although tables appear these cannot be accessed by the user 
\dt
SELECT * FROM customers; --(ERROR: permission denied)

\dv
SELECT * FROM invoice_reporting_2026_12_12; 
```

Exit `psql` with `\q`, then run the same export in the terminal as the report-only user:

```sh
python export_invoice_report.py --user Diego
```

The script prompts for Diego's password and produces the same report as the administrator. 

### Exercise 4: Compare dated reports and prioritise review

This exercise compares a new report with the latest earlier saved report, then investigates overdue balances, payment behaviour and data quality. The existing Exercise 3 exporter stays available for the original fixed-date view. Use an administrator account for this exercise because the analyses read the source tables; Diego's report-only role does not have that access.

Start PostgreSQL, activate `sql-learning`, and run the new script from the repository root in the terminal:

```sh
conda activate sql-learning
python invoice_payments_overdue_balances/generate_dated_report.py --date 2026-12-16 --user postgres
```

Enter the administrator password when prompted. The script selects the latest earlier `invoice_reporting_YYYY_MM_DD.csv` in the project folder (the existing 2026-12-12 CSV is the initial baseline for the example). It creates a dated invoice CSV, `reporting_page_YYYY_MM_DD.md` and `decision_memo_YYYY_MM_DD.md`. Existing files are never replaced: move or rename all outputs for that date before rerunning. If no earlier CSV exists, create an initial snapshot first with `--baseline` and its desired `--date`; a baseline run creates only the CSV.

The comparison covers invoices and payments through each reporting date, inclusive. It reconciles the change in signed balances using new invoices, period payments and any adjustment caused by changes to earlier source records. Newly overdue balances are shown separately using their current balances after payments; they are not added a second time to the signed-balance reconciliation. A due date becomes overdue the following day. Credits remain negative and do not offset other overdue invoices in the customer ranking.

The reporting page lists customers by share of positive overdue balances and cumulative share, individual overdue invoices, fully settled and still-open invoices, investigation signals and a billed-minus-payments reconciliation. Settlement is the first date cumulative payments reach the invoice amount; multiple payments on the same day are grouped. An allocation count greater than one is a review signal, not necessarily an error. Reconciliation checks arithmetic, not whether all source records are complete or correct.

A worked example based on the fictional seed data is available in [the 16 December reporting page](invoice_payments_overdue_balances/examples/reporting_page_2026_12_16.md) and [decision memo](invoice_payments_overdue_balances/examples/decision_memo_2026_12_16.md) within the [examples] folder. These examples use the saved 12 December CSV and do not access the live database.

#### Running the analyses in DBeaver

Start the server via the terminal, create a PostgreSQL connection in DBeaver for `127.0.0.1`, port `5432`, database `invoice_payments_overdue_balances`, and the administrator user. Open a new SQL Editor and import the [reporting_analysis.sql](invoice_payments_overdue_balances/reporting_analysis.sql). For each numbered analysis, edit the dates in its `settings` CTE, place the cursor within the statement, and choose **SQL Editor → Execute SQL Query**. Repeat for the comparison, period events, customer priority, individual invoices, settled invoices, open invoices, investigation signals and reconciliation. Results appear in DBeaver's results pane. See [DBeaver's SQL execution guide](https://dbeaver.com/docs/dbeaver/SQL-Execution/) for its editor controls.

DBeaver's date comparison reconstructs both dates from the current database; if historical source records were edited or removed, it can differ from the Python report's comparison with the saved earlier CSV. DBeaver runs these SQL analyses, while the Python command writes the dated CSV and Markdown documents. The setup script contains `psql` commands such as `\connect`, so run it using the Exercise 1 terminal command rather than executing the whole file as ordinary DBeaver SQL.

### MySQL adaptation

To adapt the schema script for MySQL 8.0.16 or later, replace the double quotes around the database name with backticks, replace `\connect` with ``USE `invoice_payments_overdue_balances`;``, and replace each `GENERATED ALWAYS AS IDENTITY` with `AUTO_INCREMENT`. Run the adapted script with the MySQL client. MySQL 8.0.16 or later enforces the `CHECK` constraints used for positive amounts.

To adapt the seed script, remove the `OVERRIDING SYSTEM VALUE` clauses and the three PostgreSQL `setval` statements. MySQL advances its `AUTO_INCREMENT` counters when the explicit IDs are inserted. The reporting exercise uses PostgreSQL date arithmetic and requires further changes for MySQL.
