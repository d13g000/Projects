#!/usr/bin/env python3
"""Export the invoice reporting view to a CSV file in the current directory."""

import argparse
import csv
import getpass
import os
from pathlib import Path
import sys
import tempfile

import psycopg


OUTPUT_FILE = Path("invoice_reporting_2026_12_12.csv")
QUERY = """
    SELECT * FROM public.invoice_reporting_2026_12_12
    ORDER BY customer_id, invoice_id
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--user", default="postgres", help="PostgreSQL user (default: postgres)")
    args = parser.parse_args()

    temporary_path = None
    try:
        password = getpass.getpass(f"PostgreSQL password for {args.user}: ")
        with psycopg.connect(
            host="127.0.0.1", port=5432, dbname="invoice_payments_overdue_balances",
            user=args.user, password=password,
        ) as connection:
            with connection.cursor() as cursor:
                cursor.execute(QUERY)
                with tempfile.NamedTemporaryFile(
                    mode="w", encoding="utf-8", newline="", dir=OUTPUT_FILE.parent,
                    prefix=".invoice_report_", suffix=".tmp", delete=False,
                ) as temporary_file:
                    temporary_path = Path(temporary_file.name)
                    writer = csv.writer(temporary_file)
                    writer.writerow([column.name for column in cursor.description])
                    for row in cursor:
                        writer.writerow(row)
        os.replace(temporary_path, OUTPUT_FILE)
        temporary_path = None
        print(f"Report saved to {OUTPUT_FILE.resolve()}")
    except (psycopg.Error, OSError, EOFError) as error:
        print(f"Could not export invoice report: {error}", file=sys.stderr)
        return 1
    finally:
        if temporary_path is not None:
            try:
                temporary_path.unlink(missing_ok=True)
            except OSError:
                pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
