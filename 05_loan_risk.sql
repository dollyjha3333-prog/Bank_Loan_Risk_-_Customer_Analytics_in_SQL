-- 05_loan_risk.sql
-- Loan portfolio and credit-risk analysis.
-- Definition used throughout: a loan is "bad" if its status is
--   B (finished, not paid)  or  D (running, client in debt).
-- Status A (finished, paid) and C (running, OK) are "good".

-- Q8. What does the loan portfolio look like by status?
SELECT status,
       status_description,
       COUNT(*)                                            AS loans,
       SUM(amount)                                         AS total_amount,
       ROUND(AVG(amount))                                  AS avg_amount,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_loans
FROM bank.loan
GROUP BY status, status_description
ORDER BY status;

-- Q9. What is the overall bad-loan rate, by number of loans and by money lent?
SELECT COUNT(*)                                                                      AS loans,
       COUNT(*) FILTER (WHERE status IN ('B', 'D'))                                  AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status IN ('B', 'D')) / COUNT(*), 1)     AS bad_loan_rate_pct,
       ROUND(100.0 * SUM(amount) FILTER (WHERE status IN ('B', 'D')) / SUM(amount), 1) AS bad_amount_pct
FROM bank.loan;

-- Q10. Do bigger loans go bad more often?
SELECT CASE WHEN amount < 50000  THEN '1: under 50k'
            WHEN amount < 100000 THEN '2: 50k-100k'
            WHEN amount < 200000 THEN '3: 100k-200k'
            ELSE                      '4: 200k and above'
       END                                                                         AS amount_band,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE status IN ('B', 'D'))                                AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status IN ('B', 'D')) / COUNT(*), 1)   AS bad_rate_pct
FROM bank.loan
GROUP BY amount_band
ORDER BY amount_band;

-- Q11. Do longer loans go bad more often?
SELECT duration_months,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE status IN ('B', 'D'))                                AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status IN ('B', 'D')) / COUNT(*), 1)   AS bad_rate_pct
FROM bank.loan
GROUP BY duration_months
ORDER BY duration_months;

-- Q12. Which regions have the highest bad-loan rate? (loan -> account -> district)
SELECT d.region,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE l.status IN ('B', 'D'))                              AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE l.status IN ('B', 'D')) / COUNT(*), 1) AS bad_rate_pct,
       ROUND(AVG(d.avg_salary))                                                    AS avg_salary,
       ROUND(AVG(d.unemployment_96), 2)                                            AS avg_unemployment_96
FROM bank.loan l
JOIN bank.account  a ON a.account_id  = l.account_id
JOIN bank.district d ON d.district_id = a.district_id
GROUP BY d.region
ORDER BY bad_rate_pct DESC;

-- Q13. Is the monthly payment a heavier burden for borrowers who go bad?
--      Burden = monthly payment as a % of the average salary in the borrower's district.
SELECT CASE WHEN l.status IN ('B', 'D') THEN 'bad' ELSE 'good' END       AS loan_quality,
       COUNT(*)                                                          AS loans,
       ROUND(AVG(l.amount))                                              AS avg_loan_amount,
       ROUND(AVG(l.monthly_payment))                                     AS avg_monthly_payment,
       ROUND(AVG(100.0 * l.monthly_payment / d.avg_salary), 1)           AS avg_payment_pct_of_salary
FROM bank.loan l
JOIN bank.account  a ON a.account_id  = l.account_id
JOIN bank.district d ON d.district_id = a.district_id
GROUP BY loan_quality
ORDER BY loan_quality;

-- Q14. Who are the borrowers? Bad-loan rate by the account owner's gender and age at the loan date.
--      A CTE (WITH ... AS) first finds the owner of each account, then we join it to the loans.
WITH owner AS (
    SELECT d.account_id, c.gender, c.birth_date
    FROM bank.disp d
    JOIN bank.client c ON c.client_id = d.client_id
    WHERE d.disp_type = 'OWNER'
)
SELECT o.gender,
       CASE WHEN EXTRACT(YEAR FROM age(l.loan_date, o.birth_date)) < 35 THEN '1: under 35'
            WHEN EXTRACT(YEAR FROM age(l.loan_date, o.birth_date)) < 50 THEN '2: 35-49'
            ELSE                                                             '3: 50 and above'
       END                                                                         AS age_at_loan,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE l.status IN ('B', 'D'))                              AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE l.status IN ('B', 'D')) / COUNT(*), 1) AS bad_rate_pct
FROM bank.loan l
JOIN owner o ON o.account_id = l.account_id
GROUP BY o.gender, age_at_loan
ORDER BY o.gender, age_at_loan;