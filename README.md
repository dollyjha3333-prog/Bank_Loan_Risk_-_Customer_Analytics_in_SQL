# Bank Loan Risk & Customer Analytics in SQL

**PostgreSQL · Data cleaning · Window functions · CTEs · Credit-risk analysis**

An end-to-end SQL project on a real Czech bank dataset (1993-1998). I loaded 1M+ raw transactions, cleaned and modelled them into a relational schema, and used 24 SQL queries to answer one business question: **which loans go bad, and why?**

![Key findings dashboard](dashboard.png)

## Headline findings

"Bad loan" = status B (finished, not paid) or D (running, client in debt). 682 loans, 76 bad.

1. **Loan size is the strongest risk signal.** Bad-loan rate is 4.0% for loans under 50k but 18.9% for loans of 200k and above, 4.7x higher (Q10).
2. **Bad loans hold more money than their share of the count.** They are 11.1% of loans but 15.1% of the amount lent (Q9).
3. **Payment burden separates good from bad.** Bad borrowers' monthly payment equals 57.5% of the average salary in their district, against 43.2% for good borrowers (Q13).
4. **Some things that look important are not.** Gender and age show no meaningful pattern (bad-loan rate 8.5-13.1% across groups, Q14). Loan duration beyond 12 months is flat at 11.5-12.3% (Q11). Cash inflow in the 6 months before the loan is almost identical for good and bad borrowers: about 29,866 vs 29,003 per month (Q19).
5. **I checked for a hidden confounder.** Loans on accounts under 6 months old looked riskier (17.6% vs about 10%, Q21), but those accounts also received bigger loans. Within the same size group, new and older accounts differ by only about 1.4 points (Q23). Loan size explains most of it.
6. **The business is concentrated.** The busiest 20% of accounts handle 51.8% of all transaction turnover; the busiest 10% handle 32.1% (Q17).
7. **Missing data was not random.** 183,114 transactions (17.3%) have no `operation` value. All of them are system-generated interest credits (`k_symbol = UROK`), so I kept them as NULL and documented why instead of guessing a value (Q3, Q7b).

## What I would recommend

These are hypotheses to test further, not proven rules.

- **Review large loans more carefully.** Loans of 200k and above default about 4-5 times as often as loans under 50k, so they deserve extra checks or tighter terms.
- **Screen on payment burden.** Compare the monthly payment with local income before approving; bad borrowers averaged 57.5% against 43.2% for good ones.
- **Do not rely on gender, age or loan duration.** None showed a meaningful signal in this data.
- **Look after the top accounts.** The busiest 20% of accounts carry about half of all turnover, so losing a few of them matters.
- **Document system-generated blanks.** Interest credits legitimately have no operation type; treating them as errors would distort reports.

## Data

The [Berka dataset](https://www.kaggle.com/datasets/marceloventura/the-berka-dataset) (PKDD'99 Discovery Challenge, collected by Petr Berka and Marta Sochorova; CC0 on Kaggle). Amounts are in Czech koruna.

| Table | Rows | Description |
|---|---|---|
| district | 77 | Demographics, salary, unemployment, crime per district |
| account | 4,500 | Bank accounts |
| client | 5,369 | Customers (birth date and gender decoded from birth number) |
| disp | 5,369 | Links clients to accounts (owner / disponent) |
| card | 892 | Payment cards |
| loan | 682 | Loans and their repayment status |
| orders | 6,471 | Standing payment orders |
| transactions | 1,056,320 | Every account transaction |

## Data model

```mermaid
erDiagram
    DISTRICT ||--o{ ACCOUNT : "home of"
    DISTRICT ||--o{ CLIENT : "home of"
    CLIENT ||--o{ DISP : "has role"
    ACCOUNT ||--o{ DISP : "accessed via"
    DISP ||--o| CARD : "issued to"
    ACCOUNT ||--o{ LOAN : "takes"
    ACCOUNT ||--o{ ORDERS : "has"
    ACCOUNT ||--o{ TRANSACTIONS : "records"

    DISTRICT {
        int district_id PK
        string district_name
        string region
        int avg_salary
        decimal unemployment_96
    }
    ACCOUNT {
        int account_id PK
        int district_id FK
        string statement_frequency
        date opened_date
    }
    CLIENT {
        int client_id PK
        int district_id FK
        string gender
        date birth_date
    }
    DISP {
        int disp_id PK
        int client_id FK
        int account_id FK
        string disp_type
    }
    CARD {
        int card_id PK
        int disp_id FK
        string card_type
        date issued_date
    }
    LOAN {
        int loan_id PK
        int account_id FK
        date loan_date
        decimal amount
        int duration_months
        string status
    }
    ORDERS {
        int order_id PK
        int account_id FK
        decimal amount
        string k_symbol
    }
    TRANSACTIONS {
        int trans_id PK
        int account_id FK
        date trans_date
        string trans_type
        decimal amount
        decimal balance
    }
```

## How the data was prepared

The data is loaded in two layers: a `raw` schema (every column as text, an exact copy of the CSVs) and a `bank` schema (typed, constrained and cleaned). This keeps the original data untouched and makes the cleaning reproducible.

- Dates stored as `YYMMDD` are converted to real dates, with the century handled explicitly so 1990s dates do not become 2000s.
- Client birth date and gender are decoded from the `birth_number` field (month + 50 means female).
- `?` and blank strings become NULL; Czech codes are translated to English labels.
- Primary keys and foreign keys are enforced, and integrity checks confirm every account has exactly one owner.

## SQL skills demonstrated

| Skill | Files |
|---|---|
| Schema design, PK/FK constraints, raw-to-clean layers | 01, 03 |
| Cleaning and type conversion (`NULLIF`, `to_date`, `CASE`) | 03 |
| Joins, integrity checks, `GROUP BY` / `HAVING`, `FILTER` | 04, 05 |
| CTEs and multi-step logic | 05, 06, 07 |
| Window functions: `LAG`, `RANK`, `NTILE`, `SUM() OVER`, `PARTITION BY` | 06 |
| Percentiles (`percentile_cont`) and cohort comparisons | 06 |
| Views | 07 |

## Repository layout

```
bank-sql-project/
├── README.md
├── dashboard.png                    key findings chart
├── 01_schema_raw.sql                raw tables
├── 02_load_raw.sql                  load the CSVs
├── 03_clean_tables.sql              typed, cleaned tables with keys
├── 04_data_profiling.sql            Q1-Q7b   data quality and profile
├── 05_loan_risk.sql                 Q8-Q14   loan portfolio and risk
├── 06_transactions_windows.sql      Q15-Q21  window functions and cash flow
├── 07_views_and_indexes.sql         Q22-Q23  view, segmentation, index demo
└── data/                            not committed: download from Kaggle
```

## How to run it

1. Install PostgreSQL and create a database: `CREATE DATABASE bank_analytics;`
2. Download the Berka CSV files from Kaggle. Create a folder called `data` next to the SQL files and put the CSV files in it.
3. From that folder, run the three build scripts with `psql` (they ask for your password):

```
psql -U postgres -d bank_analytics -f 01_schema_raw.sql
psql -U postgres -d bank_analytics -f 02_load_raw.sql
psql -U postgres -d bank_analytics -f 03_clean_tables.sql
```

4. Run `04` to `07` in any SQL client (I used VS Code with the SQLTools extension).

## Limitations

- Loans with status C and D are still running, so the true final default rate may be higher.
- Salary is the district average, not the borrower's own income, so payment burden is a proxy.
- Some groups are small (for example north Bohemia: 1 bad loan out of 61), so regional rates are indicative only.
- This is descriptive analysis: it shows which factors go together with default, not what causes it.

---
*Built as a learning project with an AI mentor (Claude). I ran and checked every query against my own PostgreSQL database; the charts above were generated from my query results.*

**Author:** Dolly Jha · [GitHub](https://github.com/dollyjha3333-prog)
