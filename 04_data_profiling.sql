-- 04_data_profiling.sql
-- Before analysing anything, check what is in the data and whether it can be trusted.

-- Q1. How many rows does each table have, and what period does it cover?
SELECT 'account' AS table_name, COUNT(*) AS row_count, MIN(opened_date) AS first_date, MAX(opened_date) AS last_date
FROM bank.account
UNION ALL
SELECT 'loan', COUNT(*), MIN(loan_date), MAX(loan_date) FROM bank.loan
UNION ALL
SELECT 'card', COUNT(*), MIN(issued_date), MAX(issued_date) FROM bank.card
UNION ALL
SELECT 'transactions', COUNT(*), MIN(trans_date), MAX(trans_date) FROM bank.transactions;

-- Q2. How many missing values are there in the transactions table?
SELECT COUNT(*)                                          AS total_rows,
       COUNT(*) FILTER (WHERE operation IS NULL)         AS missing_operation,
       COUNT(*) FILTER (WHERE k_symbol IS NULL)          AS missing_k_symbol,
       COUNT(*) FILTER (WHERE partner_bank IS NULL)      AS missing_partner_bank,
       COUNT(*) FILTER (WHERE partner_account IS NULL)   AS missing_partner_account
FROM bank.transactions;

-- Q3. What kinds of transactions exist, and how common is each?
SELECT trans_type,
       COALESCE(operation, '(missing)') AS operation,
       COUNT(*)                         AS transactions,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM bank.transactions), 2) AS pct_of_all
FROM bank.transactions
GROUP BY trans_type, operation
ORDER BY transactions DESC;

-- Q4. Integrity check: does every account have an owner?
SELECT COUNT(*) AS accounts_without_owner
FROM bank.account a
LEFT JOIN bank.disp d
       ON d.account_id = a.account_id
      AND d.disp_type = 'OWNER'
WHERE d.disp_id IS NULL;

-- Q5. Integrity check: does any account have more than one owner? (expect no rows)
SELECT account_id, COUNT(*) AS owners
FROM bank.disp
WHERE disp_type = 'OWNER'
GROUP BY account_id
HAVING COUNT(*) > 1;

-- Q6. Who are the clients? Gender and age band (age on 31 Dec 1998, the end of the data).
SELECT gender,
       CASE WHEN age < 25 THEN 'under 25'
            WHEN age < 35 THEN '25-34'
            WHEN age < 45 THEN '35-44'
            WHEN age < 55 THEN '45-54'
            WHEN age < 65 THEN '55-64'
            ELSE '65+'
       END AS age_band,
       COUNT(*) AS clients
FROM (
    SELECT gender,
           EXTRACT(YEAR FROM age(DATE '1998-12-31', birth_date))::INT AS age
    FROM bank.client
) AS c
GROUP BY gender, age_band
ORDER BY MIN(age), gender;

-- Q7. Where are the accounts? Accounts and average district salary by region.
SELECT d.region,
       COUNT(*)                   AS accounts,
       ROUND(AVG(d.avg_salary))   AS avg_district_salary
FROM bank.account a
JOIN bank.district d ON d.district_id = a.district_id
GROUP BY d.region
ORDER BY accounts DESC;

-- Q7b. What are the 183,114 transactions with a missing operation?
SELECT k_symbol, COUNT(*) AS transactions
FROM bank.transactions
WHERE operation IS NULL
GROUP BY k_symbol
ORDER BY transactions DESC;