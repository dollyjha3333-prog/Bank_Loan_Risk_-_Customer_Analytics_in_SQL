# Bank Loan Risk & Customer Analytics in SQL

**PostgreSQL · Data cleaning · Window functions · CTEs · Credit-risk analysis**

An end-to-end SQL project on a real Czech bank dataset (1993-1998). I loaded 1M+ raw transactions, cleaned and modelled them into a relational schema, and used 24 SQL queries to answer one business question: **which loans go bad, and why?**

![Key findings dashboard](images/dashboard.png)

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
    CLIENT ||--o{ DISP
