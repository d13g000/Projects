# SQL_Projects

SQL projects to complement the CS50 SQL course.

All project shoudl be run within sql-learning conda environment

```sh
conda activate sql-learning
```

## Invoice payments and overdue balances

The PostgreSQL setup script creates a database named `invoice_payments_overdue_balances.db` with three tables: `customers`, `invoices`, and `payments`. Invoices belong to customers, and payments are allocated to invoices. Dates use the SQL `DATE` type, and amounts are stored as positive integer cents.

### Start and connect to PostgreSQL

Start the local server, navigate to project directory, and check that it is accepting connections:

```sh
pg_ctl -D "$HOME/postgresql/data" -l "$HOME/postgresql/server.log" -o "-h 127.0.0.1 -p 5432" start

pg_isready -h 127.0.0.1 -p 5432
```

The readiness check should report `127.0.0.1:5432 - accepting connections`. 

### Create and seed the database

From the repository root, create the database and tables, then load the seed data:

```sh
# create databse and tables
psql 'postgresql://postgres@127.0.0.1:5432/postgres' -v ON_ERROR_STOP=1 -f create_database.sql

# log into PostgreSQL
psql 'postgresql://postgres@127.0.0.1:5432/postgres'
```

```sql
-- confirm database and table creation
-- observe databases
\l

-- use database
\c "invoice_payments_overdue_balances";

-- view tables within database
\dt 

-- view table schema
\d "customers";
\d "invoices";
\d "payments";
```

```sh
# load data into database
psql 'postgresql://postgres@127.0.0.1:5432/invoice_payments_overdue_balances' -v ON_ERROR_STOP=1 -f seed_data.sql

# log into PostgreSQL
psql 'postgresql://postgres@127.0.0.1:5432/postgres'
```
```sql
-- confirm data input
-- use database
\c "invoice_payments_overdue_balances";

-- count and view data in tables
SELECT COUNT(*) FROM "customers"; -- should return 5
SELECT * FROM "customers";

SELECT COUNT(*) FROM "invoices"; -- should return 20
SELECT * FROM "invoices";

SELECT COUNT(*) FROM "payments"; -- should return 21
SELECT * FROM "payments";
```

The seed script expects empty tables and is intended to run once. It loads fictional EUR data: 5 customers, 20 invoices, and 21 payments. Its initial analysis cutoff is 2026-12-12 inclusive; two payments are dated after that cutoff. It also advances the identity sequences so later automatically generated IDs do not collide with the seeded IDs.

### MySQL

To adapt the schema script for MySQL 8.0.16 or later, replace the double quotes around the database name with backticks, replace `\connect` with ``USE `invoice_payments_overdue_balances`;``, and replace each `GENERATED ALWAYS AS IDENTITY` with `AUTO_INCREMENT`. Run the adapted script with the MySQL client. MySQL 8.0.16 or later enforces the `CHECK` constraints used for positive amounts.

To adapt the seed script, remove the `OVERRIDING SYSTEM VALUE` clauses and the three PostgreSQL `setval` statements. MySQL advances its `AUTO_INCREMENT` counters when the explicit IDs are inserted. Load the adapted seed into the newly created database using the MySQL client.
