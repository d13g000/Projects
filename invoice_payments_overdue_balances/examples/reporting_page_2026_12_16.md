> Worked example generated from the fictional seed data and the saved 2026-12-12 CSV.

# Invoice reporting page — 2026-12-16

Previous saved report: 2026-12-12. All money is EUR; dates are inclusive. Signed balances include credits. An invoice is overdue only when its positive balance remains after its due date.

## Change in signed balances

| Measure | Amount |
| --- | --- |
| Previous signed balance | €12,750.00 |
| New invoices issued | €0.00 |
| Less payments in period | €-1,400.00 |
| Adjustment or unexplained movement | €0.00 |
| Current signed balance | €11,350.00 |

The adjustment covers changes to historical source data, removals, and payments dated before the previous cutoff against newly issued invoices. Comparing the previous CSV to the current source reconstruction found **0** changed, missing, or added invoice records.

## Invoices issued and payments received in the period

*No records.*

| Payment | Invoice | Payment date | Amount | Reference |
| --- | --- | --- | --- | --- |
| 11 | 11 | 2026-12-15 | €1,400.00 | SYN-PAY-011 |

## Overdue movement

| Measure | Amount |
| --- | --- |
| Previous overdue | €9,000.00 |
| Newly overdue: current balances | €0.00 |
| Movement on invoices overdue at both dates | €0.00 |
| Less previous balances no longer overdue | €-1,400.00 |
| Current overdue | €7,600.00 |

Newly overdue means positive and overdue now but not in the saved earlier report. Its amount is the current balance, after any payments in the period; it is not an extra component of the signed-balance bridge.

*No records.*

## Overdue age bands

| Age band | Overdue |
| --- | --- |
| 1–30 days | €1,300.00 |
| 31–60 days | €1,550.00 |
| Over 60 days | €4,750.00 |

## Customer review priority

| Customer ID | Customer | Overdue | Share of overdue | Cumulative share |
| --- | --- | --- | --- | --- |
| 2 | Fictional Retail Ltd | €2,500.00 | 32.89% | 32.89% |
| 5 | Fictional Logistics Ltd | €1,550.00 | 20.39% | 53.29% |
| 3 | Fictional Engineering Ltd | €1,500.00 | 19.74% | 73.03% |
| 1 | Fictional Advisory Ltd | €1,300.00 | 17.11% | 90.13% |
| 4 | Fictional Hospitality Ltd | €750.00 | 9.87% | 100.00% |

## Largest individual overdue balances

| Invoice | Customer | Invoice overdue | Customer overdue | Days overdue |
| --- | --- | --- | --- | --- |
| 5 | Fictional Retail Ltd | €2,000.00 | €2,500.00 | 107 |
| 9 | Fictional Engineering Ltd | €1,500.00 | €1,500.00 | 93 |
| 18 | Fictional Logistics Ltd | €1,050.00 | €1,550.00 | 46 |
| 3 | Fictional Advisory Ltd | €800.00 | €1,300.00 | 16 |
| 14 | Fictional Hospitality Ltd | €750.00 | €750.00 | 62 |
| 2 | Fictional Advisory Ltd | €500.00 | €1,300.00 | 46 |
| 6 | Fictional Retail Ltd | €500.00 | €2,500.00 | 77 |
| 19 | Fictional Logistics Ltd | €500.00 | €1,550.00 | 6 |

## Payment behaviour: fully settled

Settlement is the first date cumulative payments reach the invoice amount. Days relative to due date are negative for early settlement. Overpayments remain visible as credits.

| Invoice | Customer | Settlement date | Due date | Days after due | Signed balance |
| --- | --- | --- | --- | --- | --- |
| 1 | Fictional Advisory Ltd | 2026-09-20 | 2026-09-30 | -10 | €0.00 |
| 7 | Fictional Retail Ltd | 2026-11-20 | 2026-11-14 | 6 | €0.00 |
| 8 | Fictional Retail Ltd | 2026-12-10 | 2026-12-15 | -5 | €0.00 |
| 10 | Fictional Engineering Ltd | 2026-10-30 | 2026-10-31 | -1 | €0.00 |
| 11 | Fictional Engineering Ltd | 2026-12-15 | 2026-11-30 | 15 | €0.00 |
| 13 | Fictional Hospitality Ltd | 2026-08-10 | 2026-07-31 | 10 | €0.00 |
| 15 | Fictional Hospitality Ltd | 2026-12-05 | 2026-11-30 | 5 | €-100.00 |
| 17 | Fictional Logistics Ltd | 2026-10-15 | 2026-08-31 | 45 | €0.00 |

## Payment behaviour: still open

These invoices have not yet been fully paid; no settlement-date comparison is available.

| Invoice | Customer | Due date | Open balance |
| --- | --- | --- | --- |
| 2 | Fictional Advisory Ltd | 2026-10-31 | €500.00 |
| 3 | Fictional Advisory Ltd | 2026-11-30 | €800.00 |
| 4 | Fictional Advisory Ltd | 2026-12-31 | €1,200.00 |
| 5 | Fictional Retail Ltd | 2026-08-31 | €2,000.00 |
| 6 | Fictional Retail Ltd | 2026-09-30 | €500.00 |
| 9 | Fictional Engineering Ltd | 2026-09-14 | €1,500.00 |
| 12 | Fictional Engineering Ltd | 2027-01-04 | €600.00 |
| 14 | Fictional Hospitality Ltd | 2026-10-15 | €750.00 |
| 16 | Fictional Hospitality Ltd | 2026-12-31 | €1,600.00 |
| 18 | Fictional Logistics Ltd | 2026-10-31 | €1,050.00 |
| 19 | Fictional Logistics Ltd | 2026-12-10 | €500.00 |
| 20 | Fictional Logistics Ltd | 2027-01-09 | €450.00 |

## Investigation list

Multiple allocations are a review signal, not necessarily an error. Reference duplication is checked across payments dated by the report cutoff.

| Invoice | Customer | Reason | Details |
| --- | --- | --- | --- |
| 2 | Fictional Advisory Ltd | Multiple allocations | 2 payments; €1,000.00 paid |
| 6 | Fictional Retail Ltd | Multiple allocations | 2 payments; €1,250.00 paid |
| 10 | Fictional Engineering Ltd | Multiple allocations | 2 payments; €1,100.00 paid |
| 14 | Fictional Hospitality Ltd | Multiple allocations | 2 payments; €500.00 paid |
| 15 | Fictional Hospitality Ltd | Overpayment | Credit €100.00 |
| 17 | Fictional Logistics Ltd | Multiple allocations | 3 payments; €1,800.00 paid |

## Reconciliation

| Billed | Eligible payments | Signed balances | Difference: billed − payments − balances |
| --- | --- | --- | --- |
| €26,400.00 | €15,050.00 | €11,350.00 | €0.00 |

Only payments allocated to invoices issued by the reporting date are included in this reconciliation. A zero difference confirms arithmetic consistency, not completeness or correctness of source records.
