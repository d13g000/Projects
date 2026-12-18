-- Exercise 4: PostgreSQL. Run each numbered statement separately.
-- Edit the DATE literals in each settings CTE before execution.
-- The first comparison reconstructs both dates from current source records; it is not the saved CSV.

-- 1. Compare dates per invoice (live reconstruction, not saved snapshots)
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), dates AS (
    SELECT previous_date AS cutoff FROM settings UNION ALL SELECT report_date FROM settings
), snapshots AS (
    SELECT d.cutoff, i.invoice_id, i.invoice_date, i.due_date, i.amount_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents
    FROM dates d JOIN invoices i ON i.invoice_date <= d.cutoff
    LEFT JOIN LATERAL (
        SELECT SUM(amount_cents) AS paid_cents FROM payments
        WHERE invoice_id = i.invoice_id AND payment_date <= d.cutoff
    ) p ON TRUE
), paired AS (
    SELECT COALESCE(a.invoice_id,b.invoice_id) AS invoice_id,
           a.balance_cents AS previous_balance, b.balance_cents AS current_balance,
           a.due_date AS previous_due, b.due_date AS current_due
    FROM (SELECT * FROM snapshots WHERE cutoff = (SELECT previous_date FROM settings)) a
    FULL JOIN (SELECT * FROM snapshots WHERE cutoff = (SELECT report_date FROM settings)) b USING (invoice_id)
)
SELECT invoice_id, previous_balance, current_balance,
       COALESCE(current_balance, 0) - COALESCE(previous_balance, 0) AS balance_change,
       CASE WHEN current_balance > 0 AND current_due < s.report_date
                 AND NOT COALESCE(previous_balance > 0 AND previous_due < s.previous_date, FALSE)
            THEN current_balance ELSE 0 END AS newly_overdue_cents
FROM paired CROSS JOIN settings s ORDER BY invoice_id;

-- 2. Payments and invoices between reporting dates
WITH settings AS (SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date)
SELECT 'New invoice' AS event, i.invoice_id, i.invoice_date AS event_date, i.amount_cents
FROM invoices i CROSS JOIN settings s WHERE i.invoice_date > s.previous_date AND i.invoice_date <= s.report_date
UNION ALL
SELECT 'Payment', p.invoice_id, p.payment_date, p.amount_cents
FROM payments p JOIN invoices i ON i.invoice_id = p.invoice_id CROSS JOIN settings s
WHERE p.payment_date > s.previous_date AND p.payment_date <= s.report_date AND i.invoice_date <= s.report_date
ORDER BY event_date, invoice_id;

-- 3. Customer priority and largest individual overdue balance
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
), customer_totals AS (
    SELECT b.customer_id, b.customer_name, SUM(b.balance_cents) AS overdue_cents,
           MAX(b.balance_cents) AS largest_invoice_cents, COUNT(*) AS overdue_invoices
    FROM balances b CROSS JOIN settings s WHERE b.balance_cents > 0 AND b.due_date < s.report_date
    GROUP BY b.customer_id, b.customer_name
)
SELECT *, ROUND(100.0 * overdue_cents / NULLIF(SUM(overdue_cents) OVER (), 0), 2) AS share_percent,
       ROUND(100.0 * SUM(overdue_cents) OVER (ORDER BY overdue_cents DESC, customer_id ROWS UNBOUNDED PRECEDING)
             / NULLIF(SUM(overdue_cents) OVER (), 0), 2) AS cumulative_percent
FROM customer_totals ORDER BY overdue_cents DESC, customer_id;

-- 4. Individual overdue invoices and their customer totals
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
)
SELECT b.customer_id, b.customer_name, b.invoice_id, b.due_date, b.balance_cents,
       SUM(b.balance_cents) OVER (PARTITION BY b.customer_id) AS customer_overdue_cents,
       s.report_date - b.due_date AS days_overdue
FROM balances b CROSS JOIN settings s WHERE b.balance_cents > 0 AND b.due_date < s.report_date
ORDER BY b.balance_cents DESC, b.invoice_id;

-- 5. Fully settled invoices: date cumulative payments first reach the invoice amount
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
), daily AS (
    SELECT p.invoice_id, p.payment_date, SUM(p.amount_cents) AS paid_that_day
    FROM payments p CROSS JOIN settings s WHERE p.payment_date <= s.report_date
    GROUP BY p.invoice_id, p.payment_date
), cumulative AS (
    SELECT *, SUM(paid_that_day) OVER (PARTITION BY invoice_id ORDER BY payment_date ROWS UNBOUNDED PRECEDING) AS total_paid
    FROM daily
), settlement AS (
    SELECT c.invoice_id, MIN(c.payment_date) AS settled_date FROM cumulative c
    JOIN balances b ON b.invoice_id = c.invoice_id WHERE c.total_paid >= b.amount_cents GROUP BY c.invoice_id
)
SELECT b.customer_name, b.invoice_id, b.due_date, s.settled_date,
       s.settled_date - b.due_date AS days_after_due, b.balance_cents
FROM balances b JOIN settlement s ON s.invoice_id = b.invoice_id
WHERE b.balance_cents <= 0 ORDER BY b.invoice_id;

-- 6. Still-open invoices: no settlement-date comparison
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
)
SELECT customer_name, invoice_id, invoice_date, due_date, amount_cents, paid_cents, balance_cents
FROM balances WHERE balance_cents > 0 ORDER BY due_date, invoice_id;

-- 7. Investigation signals
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
), duplicate_refs AS (
    SELECT p.payment_reference FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date AND p.payment_reference IS NOT NULL AND p.payment_reference <> ''
    GROUP BY p.payment_reference HAVING COUNT(*) > 1
), flags AS (
    SELECT b.invoice_id, b.customer_name, 'Overpayment' AS reason, ('Credit cents: ' || -b.balance_cents) AS details
    FROM balances b WHERE b.balance_cents < 0
    UNION ALL SELECT b.invoice_id, b.customer_name, 'Multiple allocations', ('Payment count: ' || b.payment_count)
    FROM balances b WHERE b.payment_count > 1
    UNION ALL SELECT b.invoice_id, b.customer_name, 'Due before issue', ('Due: ' || b.due_date || ', issued: ' || b.invoice_date)
    FROM balances b WHERE b.due_date < b.invoice_date
    UNION ALL SELECT b.invoice_id, b.customer_name, 'Payment before issue', ('Payment ID: ' || p.payment_id)
    FROM balances b JOIN payments p ON p.invoice_id = b.invoice_id CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date AND p.payment_date < b.invoice_date
    UNION ALL SELECT b.invoice_id, b.customer_name, 'Duplicate payment reference', ('Payment ID: ' || p.payment_id || ', reference: ' || p.payment_reference)
    FROM balances b JOIN payments p ON p.invoice_id = b.invoice_id JOIN duplicate_refs r ON r.payment_reference = p.payment_reference
    CROSS JOIN settings s WHERE p.payment_date <= s.report_date
)
SELECT * FROM flags ORDER BY invoice_id, reason, details;

-- 8. Reconciliation of billed, eligible payments and signed balances
WITH settings AS (
    SELECT DATE '2026-12-12' AS previous_date, DATE '2026-12-16' AS report_date
), eligible_payments AS (
    SELECT p.invoice_id, SUM(p.amount_cents) AS paid_cents, COUNT(*) AS payment_count
    FROM payments p CROSS JOIN settings s
    WHERE p.payment_date <= s.report_date GROUP BY p.invoice_id
), balances AS (
    SELECT c.customer_id, c.customer_name, i.invoice_id, i.invoice_date, i.due_date,
           i.amount_cents, COALESCE(p.paid_cents, 0) AS paid_cents,
           i.amount_cents - COALESCE(p.paid_cents, 0) AS balance_cents,
           COALESCE(p.payment_count, 0) AS payment_count
    FROM invoices i JOIN customers c ON c.customer_id = i.customer_id
    LEFT JOIN eligible_payments p ON p.invoice_id = i.invoice_id
    CROSS JOIN settings s WHERE i.invoice_date <= s.report_date
)
SELECT COALESCE(SUM(amount_cents), 0) AS billed_cents,
       COALESCE(SUM(paid_cents), 0) AS eligible_paid_cents,
       COALESCE(SUM(balance_cents), 0) AS signed_balance_cents,
       COALESCE(SUM(amount_cents), 0) - COALESCE(SUM(paid_cents), 0) - COALESCE(SUM(balance_cents), 0) AS difference_cents
FROM balances;

