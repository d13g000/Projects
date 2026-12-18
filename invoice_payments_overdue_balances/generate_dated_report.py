#!/usr/bin/env python3
"""Create an invoice report for a reporting date and compare a saved earlier report."""

import argparse
import csv
from collections import Counter, defaultdict
from datetime import date
from decimal import Decimal
import getpass
import os
from pathlib import Path
import re
import sys

import psycopg
from psycopg.rows import dict_row

REPORT_DIR = Path(__file__).resolve().parent
COLUMNS = ('customer_id', 'customer_name', 'sector', 'invoice_id', 'invoice_date',
           'due_date', 'amount_cents', 'paid_cents', 'balance_cents', 'days_overdue', 'age_band')
NAME = re.compile(r'^invoice_reporting_(\d{4})_(\d{2})_(\d{2})\.csv$')


def read_snapshot(path):
    with path.open(encoding='utf-8-sig', newline='') as source:
        reader = csv.DictReader(source)
        if not reader.fieldnames or not set(COLUMNS).issubset(reader.fieldnames):
            raise ValueError(f'Invalid snapshot columns: {path.name}')
        rows = {}
        for row in reader:
            invoice_id = int(row['invoice_id'])
            if invoice_id in rows:
                raise ValueError(f'Duplicate invoice {invoice_id} in {path.name}')
            for key in ('customer_id', 'invoice_id', 'amount_cents', 'paid_cents', 'balance_cents', 'days_overdue'):
                row[key] = int(row[key])
            for key in ('invoice_date', 'due_date'):
                row[key] = date.fromisoformat(row[key])
            if row['balance_cents'] != row['amount_cents'] - row['paid_cents']:
                raise ValueError(f'Invalid balance for invoice {invoice_id} in {path.name}')
            rows[invoice_id] = row
        return rows


def previous_snapshot(report_date, directory):
    matches = []
    for path in directory.iterdir():
        match = NAME.fullmatch(path.name)
        if match:
            try:
                day = date(*map(int, match.groups()))
            except ValueError:
                continue
            if day < report_date:
                matches.append((day, path))
    return max(matches, default=(None, None), key=lambda x: x[0])


def analyse(as_of, invoices, payments):
    """Use payment dates inclusive; group same-day payments before settlement tests."""
    relevant = {r['invoice_id']: r for r in invoices if r['invoice_date'] <= as_of}
    by_invoice = defaultdict(list)
    for payment in payments:
        if payment['payment_date'] <= as_of:
            by_invoice[payment['invoice_id']].append(payment)
    report, settled, opened, flags = [], [], [], []
    refs = Counter(p['payment_reference'] for p in payments
                   if p['payment_date'] <= as_of and p['payment_reference'])
    for invoice in sorted(relevant.values(), key=lambda r: (r['customer_id'], r['invoice_id'])):
        iid = invoice['invoice_id']
        allocations = by_invoice[iid]
        paid = sum(p['amount_cents'] for p in allocations)
        balance = invoice['amount_cents'] - paid
        days = max((as_of - invoice['due_date']).days, 0) if balance > 0 else 0
        band = ('1–30 days' if days <= 30 else '31–60 days' if days <= 60 else 'Over 60 days') if days else ''
        row = {key: invoice[key] for key in COLUMNS if key in invoice}
        row.update(paid_cents=paid, balance_cents=balance, days_overdue=days, age_band=band)
        report.append(row)
        if balance <= 0:
            totals = defaultdict(int)
            for p in allocations:
                totals[p['payment_date']] += p['amount_cents']
            cumulative, settlement = 0, None
            for day, amount in sorted(totals.items()):
                cumulative += amount
                if cumulative >= invoice['amount_cents']:
                    settlement = day
                    break
            settled.append((iid, invoice['customer_name'], settlement, invoice['due_date'],
                            (settlement - invoice['due_date']).days, balance))
        else:
            opened.append((iid, invoice['customer_name'], invoice['due_date'], balance))
        def flag(kind, detail):
            flags.append((iid, invoice['customer_name'], kind, detail))
        if balance < 0:
            flag('Overpayment', f'Credit {money(-balance)}')
        if len(allocations) > 1:
            flag('Multiple allocations', f'{len(allocations)} payments; {money(paid)} paid')
        if invoice['due_date'] < invoice['invoice_date']:
            flag('Due before issue', f"{invoice['due_date']} before {invoice['invoice_date']}")
        for p in allocations:
            if p['payment_date'] < invoice['invoice_date']:
                flag('Payment before issue', f"Payment {p['payment_id']} on {p['payment_date']}")
            if p['payment_reference'] and refs[p['payment_reference']] > 1:
                flag('Duplicate payment reference', f"Payment {p['payment_id']}: {p['payment_reference']}")
    return report, settled, opened, flags


def money(cents):
    return f'€{Decimal(cents) / 100:,.2f}'


def table(headers, rows):
    def escape(value):
        return str(value if value is not None else '').replace('|', '\\|').replace('\n', ' ')
    output = ['| ' + ' | '.join(headers) + ' |', '| ' + ' | '.join('---' for _ in headers) + ' |']
    output += ['| ' + ' | '.join(escape(v) for v in row) + ' |' for row in rows]
    return '\n'.join(output) if len(output) > 2 else '*No records.*'


def render(as_of, prior_date, prior, invoices, payments):
    report, settled, opened, flags = analyse(as_of, invoices, payments)
    current = {r['invoice_id']: r for r in report}
    previous_total = sum(r['balance_cents'] for r in prior.values())
    billed = sum(r['amount_cents'] for r in report)
    paid = sum(r['paid_cents'] for r in report)
    total = sum(r['balance_cents'] for r in report)
    new_billed = sum(r['amount_cents'] for r in report if prior_date < r['invoice_date'] <= as_of)
    period_payments = sum(p['amount_cents'] for p in payments if prior_date < p['payment_date'] <= as_of and p['invoice_id'] in current)
    residual = total - previous_total - new_billed + period_payments
    prior_rebuilt = {r['invoice_id']: r for r in analyse(prior_date, invoices, payments)[0]}
    mismatch = sum(1 for iid in set(prior) | set(prior_rebuilt)
                   if iid not in prior or iid not in prior_rebuilt or
                   any(prior[iid][k] != prior_rebuilt[iid][k] for k in ('customer_id', 'invoice_date', 'due_date', 'amount_cents', 'paid_cents', 'balance_cents')))
    newly_overdue = [r for r in report if r['days_overdue'] > 0 and
                     (r['invoice_id'] not in prior or prior[r['invoice_id']]['days_overdue'] <= 0)]
    overdue = [r for r in report if r['days_overdue'] > 0]
    previous_overdue = sum(r['balance_cents'] for r in prior.values() if r['days_overdue'] > 0)
    overdue_total = sum(r['balance_cents'] for r in overdue)
    issued = [r for r in report if prior_date < r['invoice_date'] <= as_of]
    paid_in_period = [p for p in payments if prior_date < p['payment_date'] <= as_of and p['invoice_id'] in current]
    age_totals = [(band, sum(r['balance_cents'] for r in overdue if r['age_band'] == band)) for band in ('1–30 days', '31–60 days', 'Over 60 days')]
    old_overdue_ids = {iid for iid, r in prior.items() if r['days_overdue'] > 0}
    new_ids = {r['invoice_id'] for r in newly_overdue}
    exited = sum(prior[iid]['balance_cents'] for iid in old_overdue_ids if iid not in current or current[iid]['days_overdue'] == 0)
    retained_change = sum(r['balance_cents'] - prior[r['invoice_id']]['balance_cents'] for r in overdue if r['invoice_id'] in old_overdue_ids)
    new_overdue_total = sum(r['balance_cents'] for r in newly_overdue)
    totals = defaultdict(int)
    for r in overdue:
        totals[(r['customer_id'], r['customer_name'])] += r['balance_cents']
    ranked = sorted(totals.items(), key=lambda pair: (-pair[1], pair[0][0]))
    cumulative, rankings = 0, []
    for (cid, customer), value in ranked:
        cumulative += value
        percent = lambda n: f'{Decimal(n) * 100 / overdue_total:.2f}%' if overdue_total else '0.00%'
        rankings.append((cid, customer, money(value), percent(value), percent(cumulative)))
    largest = sorted(overdue, key=lambda r: (-r['balance_cents'], r['invoice_id']))
    reconciliation = billed - paid - total
    page = f'''# Invoice reporting page — {as_of}

Previous saved report: {prior_date}. All money is EUR; dates are inclusive. Signed balances include credits. An invoice is overdue only when its positive balance remains after its due date.

## Change in signed balances

{table(('Measure', 'Amount'), [('Previous signed balance', money(previous_total)), ('New invoices issued', money(new_billed)), ('Less payments in period', money(-period_payments)), ('Adjustment or unexplained movement', money(residual)), ('Current signed balance', money(total))])}

The adjustment covers changes to historical source data, removals, and payments dated before the previous cutoff against newly issued invoices. Comparing the previous CSV to the current source reconstruction found **{mismatch}** changed, missing, or added invoice records.

## Invoices issued and payments received in the period

{table(('New invoice', 'Customer', 'Issue date', 'Amount'), [(r['invoice_id'], r['customer_name'], r['invoice_date'], money(r['amount_cents'])) for r in issued])}

{table(('Payment', 'Invoice', 'Payment date', 'Amount', 'Reference'), [(p['payment_id'], p['invoice_id'], p['payment_date'], money(p['amount_cents']), p['payment_reference'] or '') for p in paid_in_period])}

## Overdue movement

{table(('Measure', 'Amount'), [('Previous overdue', money(previous_overdue)), ('Newly overdue: current balances', money(new_overdue_total)), ('Movement on invoices overdue at both dates', money(retained_change)), ('Less previous balances no longer overdue', money(-exited)), ('Current overdue', money(overdue_total))])}

Newly overdue means positive and overdue now but not in the saved earlier report. Its amount is the current balance, after any payments in the period; it is not an extra component of the signed-balance bridge.

{table(('Newly overdue invoice', 'Customer', 'Due date', 'Current balance'), [(r['invoice_id'], r['customer_name'], r['due_date'], money(r['balance_cents'])) for r in newly_overdue])}

## Overdue age bands

{table(('Age band', 'Overdue'), [(band, money(value)) for band, value in age_totals])}

## Customer review priority

{table(('Customer ID', 'Customer', 'Overdue', 'Share of overdue', 'Cumulative share'), rankings)}

## Largest individual overdue balances

{table(('Invoice', 'Customer', 'Invoice overdue', 'Customer overdue', 'Days overdue'), [(r['invoice_id'], r['customer_name'], money(r['balance_cents']), money(totals[(r['customer_id'], r['customer_name'])]), r['days_overdue']) for r in largest])}

## Payment behaviour: fully settled

Settlement is the first date cumulative payments reach the invoice amount. Days relative to due date are negative for early settlement. Overpayments remain visible as credits.

{table(('Invoice', 'Customer', 'Settlement date', 'Due date', 'Days after due', 'Signed balance'), [(iid, c, day, due, delta, money(balance)) for iid, c, day, due, delta, balance in settled])}

## Payment behaviour: still open

These invoices have not yet been fully paid; no settlement-date comparison is available.

{table(('Invoice', 'Customer', 'Due date', 'Open balance'), [(iid, c, due, money(balance)) for iid, c, due, balance in opened])}

## Investigation list

Multiple allocations are a review signal, not necessarily an error. Reference duplication is checked across payments dated by the report cutoff.

{table(('Invoice', 'Customer', 'Reason', 'Details'), flags)}

## Reconciliation

{table(('Billed', 'Eligible payments', 'Signed balances', 'Difference: billed − payments − balances'), [(money(billed), money(paid), money(total), money(reconciliation))])}

Only payments allocated to invoices issued by the reporting date are included in this reconciliation. A zero difference confirms arithmetic consistency, not completeness or correctness of source records.
'''
    top = rankings[0] if rankings else None
    first = report[0] if report else None
    source = next((r for r in report if any(p['invoice_id'] == r['invoice_id'] and p['payment_date'] <= as_of for p in payments)), first)
    trace = '*No invoice records are available for a source trace.*'
    if source:
        matching = [p for p in payments if p['invoice_id'] == source['invoice_id'] and p['payment_date'] <= as_of]
        payment_desc = ', '.join(f"payment {p['payment_id']} on {p['payment_date']} ({money(p['amount_cents'])})" for p in matching) or 'no eligible payments'
        trace = f"Invoice {source['invoice_id']} for {source['customer_name']} was billed {money(source['amount_cents'])} on {source['invoice_date']}; {payment_desc}. Eligible payments total {money(source['paid_cents'])}, leaving {money(source['balance_cents'])} at {as_of}."
    customer_finding = (f"{top[1]} accounts for {top[2]} of {money(overdue_total)} overdue ({top[3]}) at {as_of}." if top else f'At {as_of}, overdue balances total {money(0)} across {len(report)} invoices; no customer has an overdue share.')
    action1 = f'Prioritise {top[1]} for review of {top[2]} overdue.' if top else 'Monitor open invoices for overdue balances.'
    action2 = f'Review the {len(flags)} investigation flags against source records.' if flags else 'Review payment allocations and new data exceptions at the next reporting date.'
    memo = f'''# Decision memo — {as_of}

Previous saved report: {prior_date}.

## Findings

1. Signed balances moved from {money(previous_total)} to {money(total)} across {len(prior)} prior and {len(report)} current invoices between {prior_date} and {as_of}; period payments were {money(period_payments)}.
2. {customer_finding}
3. {len(flags)} investigation flags were raised across {len(report)} invoices at {as_of}; billed {money(billed)} less eligible payments {money(paid)} reconciles to {money(total)} signed balances.

## Recommended actions

1. {action1}
2. {action2}

## Limitation

The previous snapshot is compared with current source records; backdated edits or deleted transactions can produce an adjustment. A zero arithmetic reconciliation does not establish source completeness.

## Source trace

{trace}
'''
    return report, page, memo


def write_outputs(directory, as_of, report, page, memo):
    stamp = as_of.strftime('%Y_%m_%d')
    paths = [directory / f'invoice_reporting_{stamp}.csv', directory / f'reporting_page_{stamp}.md', directory / f'decision_memo_{stamp}.md']
    # Exclusive creation protects earlier outputs, including under concurrent runs.
    created = []
    try:
        for path in paths:
            descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
            created.append(path)
            with os.fdopen(descriptor, 'w', encoding='utf-8', newline='') as handle:
                if path.suffix == '.csv':
                    writer = csv.DictWriter(handle, fieldnames=COLUMNS, extrasaction='ignore')
                    writer.writeheader()
                    writer.writerows(report)
                else:
                    handle.write(page if path == paths[1] else memo)
    except BaseException:
        for path in created:
            path.unlink(missing_ok=True)
        raise
    return paths


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--date', required=True, type=date.fromisoformat, help='Reporting date in YYYY-MM-DD format')
    parser.add_argument('--user', default='postgres', help='PostgreSQL administrator (default: postgres)')
    parser.add_argument('--baseline', action='store_true', help='Save an initial dated snapshot without a comparison')
    args = parser.parse_args()
    try:
        prior_date, prior_path = previous_snapshot(args.date, REPORT_DIR)
        if prior_path is None and not args.baseline:
            raise ValueError('No earlier dated snapshot found. Run with --baseline to create one first.')
        if prior_path is not None and args.baseline:
            raise ValueError('An earlier snapshot already exists; run without --baseline to compare it.')
        prior = read_snapshot(prior_path) if prior_path is not None else None
        stamp = args.date.strftime('%Y_%m_%d')
        names = [f'invoice_reporting_{stamp}.csv'] if args.baseline else [f'invoice_reporting_{stamp}.csv', f'reporting_page_{stamp}.md', f'decision_memo_{stamp}.md']
        for name in names:
            if (REPORT_DIR / name).exists():
                raise FileExistsError(f'{name} already exists; choose another date or move the existing files.')
        password = getpass.getpass(f'PostgreSQL password for {args.user}: ')
        with psycopg.connect(host='127.0.0.1', port=5432, dbname='invoice_payments_overdue_balances', user=args.user, password=password, row_factory=dict_row) as connection:
            with connection.cursor() as cursor:
                cursor.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY')
                cursor.execute('SELECT i.*, c.customer_name, c.sector FROM public.invoices i JOIN public.customers c ON c.customer_id = i.customer_id')
                invoices = cursor.fetchall()
                cursor.execute('SELECT * FROM public.payments WHERE payment_date <= %s ORDER BY payment_date, payment_id', (args.date,))
                payments = cursor.fetchall()
        if args.baseline:
            report = analyse(args.date, invoices, payments)[0]
            path = REPORT_DIR / names[0]
            descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
            try:
                with os.fdopen(descriptor, 'w', encoding='utf-8', newline='') as handle:
                    writer = csv.DictWriter(handle, fieldnames=COLUMNS, extrasaction='ignore')
                    writer.writeheader()
                    writer.writerows(report)
            except BaseException:
                path.unlink(missing_ok=True)
                raise
            paths = [path]
        else:
            report, page, memo = render(args.date, prior_date, prior, invoices, payments)
            paths = write_outputs(REPORT_DIR, args.date, report, page, memo)
        for path in paths:
            print(f'Created {path}')
    except (psycopg.Error, OSError, ValueError, KeyError, EOFError) as error:
        print(f'Could not create report: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
