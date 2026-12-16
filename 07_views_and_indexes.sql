-- 07_views_and_indexes.sql
-- Part A: a reusable view that bundles the joins every loan analysis needs.
-- Part B: an index, with EXPLAIN ANALYZE before and after to prove it makes queries faster.

-- ============================================================
-- Part A. View: one row per loan, with everything an analyst usually needs
-- ============================================================
CREATE OR REPLACE VIEW bank.v_loan_master AS
WITH owner AS (
    SELECT d.account_id, c.gender, c.birth_date
    FROM bank.disp d
    JOIN bank.client c ON c.client_id = d.client_id
    WHERE d.disp_type = 'OWNER'
)
SELECT l.loan_id,
       l.account_id,
       l.loan_date,
       l.amount,
       l.duration_months,
       l.monthly_payment,
       l.status,
       CASE WHEN l.status IN ('B', 'D') THEN 'bad' ELSE 'good' END                  AS loan_quality,
       d.district_name,
       d.region,
       d.avg_salary,
       d.unemployment_96,
       ROUND(100.0 * l.monthly_payment / d.avg_salary, 1)                           AS payment_pct_of_salary,
       o.gender,
       EXTRACT(YEAR FROM age(l.loan_date, o.birth_date))::INT                       AS age_at_loan,
       (EXTRACT(YEAR  FROM age(l.loan_date, a.opened_date)) * 12
        + EXTRACT(MONTH FROM age(l.loan_date, a.opened_date)))::INT                 AS account_age_months
FROM bank.loan l
JOIN bank.account  a ON a.account_id  = l.account_id
JOIN bank.district d ON d.district_id = a.district_id
JOIN owner         o ON o.account_id  = l.account_id;

-- Check: the view should return exactly one row per loan (682).
SELECT COUNT(*) AS loans_in_view FROM bank.v_loan_master;

-- Q22. Combine the signals found earlier: big loans (200k and above) on accounts under 12 months old,
--      compared with every other loan. Notice how short the query is now that the view does the joins.
SELECT CASE WHEN amount >= 200000 AND account_age_months < 12
            THEN 'big loan on new account'
            ELSE 'all other loans'
       END                                                                         AS segment,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE loan_quality = 'bad')                                AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE loan_quality = 'bad') / COUNT(*), 1)   AS bad_rate_pct,
       ROUND(AVG(payment_pct_of_salary), 1)                                        AS avg_payment_pct_of_salary
FROM bank.v_loan_master
GROUP BY segment
ORDER BY segment;

-- ============================================================
-- Part B. Index: make "find one account's transactions" fast
-- ============================================================
-- Step 0 (only needed when re-running this file): remove the index so the BEFORE test is honest.
DROP INDEX IF EXISTS bank.idx_transactions_account_date;

-- Step 1. BEFORE: how does PostgreSQL find one account's transactions with no index?
EXPLAIN ANALYZE
SELECT *
FROM bank.transactions
WHERE account_id = 2378
ORDER BY trans_date;

-- Step 2. Create the index: account first (the filter), then date (the sort).
CREATE INDEX IF NOT EXISTS idx_transactions_account_date
    ON bank.transactions (account_id, trans_date);
ANALYZE bank.transactions;

-- Step 3. AFTER: the same query again. Compare the plan type and the Execution Time line.
EXPLAIN ANALYZE
SELECT *
FROM bank.transactions
WHERE account_id = 2378
ORDER BY trans_date;

-- Q23. Are loan size and account age two separate risk signals, or one signal in disguise?
--      Split every loan into big/smaller and new/older account, and compare the four groups.
SELECT CASE WHEN amount >= 200000        THEN 'big (200k and above)' ELSE 'smaller (under 200k)' END AS loan_size,
       CASE WHEN account_age_months < 12 THEN 'new account (under 12 months)' ELSE 'older account' END AS account_age,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE loan_quality = 'bad')                                AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE loan_quality = 'bad') / COUNT(*), 1)   AS bad_rate_pct
FROM bank.v_loan_master
GROUP BY loan_size, account_age
ORDER BY loan_size, account_age;