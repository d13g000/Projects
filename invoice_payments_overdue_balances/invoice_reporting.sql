-- Exercise 2: Run each statement separately in psql. Reporting date: 2026-12-12.

-- 1. Invoices received by each customer
SELECT c.customer_id, c.customer_name, i.invoice_id,
       i.invoice_date, i.due_date, i.amount_cents
FROM customers AS c
JOIN invoices AS i ON i.customer_id = c.customer_id
WHERE i.invoice_date <= DATE '2026-12-12'
ORDER BY c.customer_id, i.invoice_id;

-- 2. Payments received by the reporting date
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

-- 3. Outstanding balance per invoice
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

-- 4. Overdue balances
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

-- 5. Overdue balances by age band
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

-- 6. Customers with the largest overdue balances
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

-- Create the reusable invoice-level view after working through the questions.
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
