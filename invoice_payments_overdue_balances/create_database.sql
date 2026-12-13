-- Run with psql while connected to an existing database, such as postgres:
--   psql 'postgresql://postgres@127.0.0.1:5432/postgres' -v ON_ERROR_STOP=1 -f invoice_payments_overdue_balances/create_database.sql
-- The connecting role must have permission to create databases.
--
-- MySQL 8.0.16 or later adaptation:
--   * Replace the double quotes around the database name with backticks.
--   * Replace the psql \connect command with USE `invoice_payments_overdue_balances.db`;
--   * Replace each GENERATED ALWAYS AS IDENTITY with AUTO_INCREMENT.
--   * Run the adapted script with the mysql client. MySQL 8.0.16 or later
--     enforces the CHECK constraints below.

CREATE DATABASE "invoice_payments_overdue_balances";
\connect "invoice_payments_overdue_balances"

CREATE TABLE customers (
    customer_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_name TEXT NOT NULL,
    sector TEXT
);

CREATE TABLE invoices (
    invoice_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    invoice_date DATE NOT NULL,
    due_date DATE NOT NULL,
    amount_cents BIGINT NOT NULL CHECK (amount_cents > 0),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE payments (
    payment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invoice_id INTEGER NOT NULL,
    payment_date DATE NOT NULL,
    amount_cents BIGINT NOT NULL CHECK (amount_cents > 0),
    payment_reference TEXT,
    FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
);
