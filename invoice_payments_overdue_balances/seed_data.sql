-- Synthetic invoice-payment practice data. All entities and transactions are fictional.

-- Assumes the previously recommended schema and empty customers, invoices and payments tables.

-- Currency EUR. Amounts are INTEGER cents. Dates are ISO YYYY-MM-DD.

-- Initial analysis cutoff 2026-12-12, inclusive.

-- Two payments occur after the cutoff, on 2026-12-15 and 2026-12-20.

-- Run once against the database after creating the schema; tables must be empty.
-- For MySQL 8.0.16 or later, remove each OVERRIDING SYSTEM VALUE clause
-- and the three setval statements. Explicit AUTO_INCREMENT values advance
-- MySQL's counters automatically.

BEGIN TRANSACTION;

INSERT INTO "customers" ("customer_id", "customer_name", "sector") OVERRIDING SYSTEM VALUE VALUES
    (1, 'Fictional Advisory Ltd', 'Professional services'),
    (2, 'Fictional Retail Ltd', 'Retail'),
    (3, 'Fictional Engineering Ltd', 'Engineering'),
    (4, 'Fictional Hospitality Ltd', 'Hospitality'),
    (5, 'Fictional Logistics Ltd', 'Logistics');

INSERT INTO "invoices" ("invoice_id", "customer_id", "invoice_date", "due_date", "amount_cents") OVERRIDING SYSTEM VALUE VALUES
    (1, 1, '2026-09-01', '2026-09-30', 100000),
    (2, 1, '2026-10-01', '2026-10-31', 150000),
    (3, 1, '2026-11-01', '2026-11-30', 80000),
    (4, 1, '2026-12-01', '2026-12-31', 120000),
    (5, 2, '2026-08-01', '2026-08-31', 200000),
    (6, 2, '2026-09-01', '2026-09-30', 175000),
    (7, 2, '2026-10-15', '2026-11-14', 95000),
    (8, 2, '2026-11-15', '2026-12-15', 60000),
    (9, 3, '2026-08-15', '2026-09-14', 250000),
    (10, 3, '2026-10-01', '2026-10-31', 110000),
    (11, 3, '2026-11-01', '2026-11-30', 140000),
    (12, 3, '2026-12-05', '2027-01-04', 90000),
    (13, 4, '2026-07-01', '2026-07-31', 300000),
    (14, 4, '2026-09-15', '2026-10-15', 125000),
    (15, 4, '2026-11-01', '2026-11-30', 70000),
    (16, 4, '2026-12-01', '2026-12-31', 160000),
    (17, 5, '2026-08-01', '2026-08-31', 180000),
    (18, 5, '2026-10-01', '2026-10-31', 105000),
    (19, 5, '2026-11-10', '2026-12-10', 85000),
    (20, 5, '2026-12-10', '2027-01-09', 45000);

INSERT INTO "payments" ("payment_id", "invoice_id", "payment_date", "amount_cents", "payment_reference") OVERRIDING SYSTEM VALUE VALUES
    (1, 1, '2026-09-20', 100000, 'SYN-PAY-001'),
    (2, 2, '2026-10-15', 50000, 'SYN-PAY-002'),
    (3, 2, '2026-11-15', 50000, 'SYN-PAY-003'),
    (4, 6, '2026-09-20', 75000, 'SYN-PAY-004'),
    (5, 6, '2026-10-20', 50000, 'SYN-PAY-005'),
    (6, 7, '2026-11-20', 95000, 'SYN-PAY-006'),
    (7, 8, '2026-12-10', 60000, 'SYN-PAY-007'),
    (8, 9, '2026-09-10', 100000, 'SYN-PAY-008'),
    (9, 10, '2026-10-15', 55000, 'SYN-PAY-009'),
    (10, 10, '2026-10-30', 55000, 'SYN-PAY-010'),
    (11, 11, '2026-12-15', 140000, 'SYN-PAY-011'),
    (12, 12, '2026-12-08', 30000, 'SYN-PAY-012'),
    (13, 13, '2026-08-10', 300000, 'SYN-PAY-013'),
    (14, 14, '2026-10-01', 25000, 'SYN-PAY-014'),
    (15, 14, '2026-11-01', 25000, 'SYN-PAY-015'),
    (16, 15, '2026-12-05', 80000, 'SYN-PAY-016'),
    (17, 17, '2026-08-15', 60000, 'SYN-PAY-017'),
    (18, 17, '2026-09-15', 60000, 'SYN-PAY-018'),
    (19, 17, '2026-10-15', 60000, 'SYN-PAY-019'),
    (20, 19, '2026-12-10', 35000, 'SYN-PAY-020'),
    (21, 19, '2026-12-20', 50000, 'SYN-PAY-021');

-- Explicit identity values do not advance PostgreSQL's sequences.
SELECT setval(pg_get_serial_sequence('customers', 'customer_id'), (SELECT MAX(customer_id) FROM customers));
SELECT setval(pg_get_serial_sequence('invoices', 'invoice_id'), (SELECT MAX(invoice_id) FROM invoices));
SELECT setval(pg_get_serial_sequence('payments', 'payment_id'), (SELECT MAX(payment_id) FROM payments));

COMMIT;
