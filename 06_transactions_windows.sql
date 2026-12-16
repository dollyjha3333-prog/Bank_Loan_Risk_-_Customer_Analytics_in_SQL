-- 06_transactions_windows.sql
-- Transaction behaviour and window functions.
-- Window functions (OVER) look at other rows without collapsing them,
-- so each row keeps its identity but can see its neighbours or its group.
-- Labels used: trans_type is 'credit' (money in) or 'withdrawal' (money out).

-- Q15. Monthly money in and out, with month-over-month growth of credits (LAG).
WITH monthly AS (
    SELECT date_trunc('month', trans_date)::date                    AS trans_month,
           SUM(amount) FILTER (WHERE trans_type = 'credit')         AS credits,
           SUM(amount) FILTER (WHERE trans_type = 'withdrawal')     AS withdrawals
    FROM bank.transactions
    GROUP BY date_trunc('month', trans_date)
),
with_prev AS (
    SELECT trans_month,
           credits,
           withdrawals,
           LAG(credits) OVER (ORDER BY trans_month) AS prev_month_credits
    FROM monthly
)
SELECT trans_month,
       credits,
       withdrawals,
       credits - withdrawals                                                   AS net_flow,
       prev_month_credits,
       ROUND(100.0 * (credits - prev_month_credits) / NULLIF(prev_month_credits, 0), 1) AS credits_mom_pct
FROM with_prev
ORDER BY trans_month;

-- Q16. Top 10 accounts by total credits (RANK).
--      A window function cannot be filtered in WHERE directly, so we rank inside a CTE and filter after.
WITH account_credits AS (
    SELECT account_id,
           SUM(amount) AS total_credits,
           COUNT(*)    AS credit_txns
    FROM bank.transactions
    WHERE trans_type = 'credit'
    GROUP BY account_id
),
ranked AS (
    SELECT account_id,
           total_credits,
           credit_txns,
           RANK() OVER (ORDER BY total_credits DESC) AS credit_rank
    FROM account_credits
)
SELECT r.credit_rank,
       r.account_id,
       d.district_name,
       d.region,
       r.total_credits,
       r.credit_txns
FROM ranked r
JOIN bank.account  a ON a.account_id  = r.account_id
JOIN bank.district d ON d.district_id = a.district_id
WHERE r.credit_rank <= 10
ORDER BY r.credit_rank;

-- Q17. How concentrated is the business? Split accounts into 10 equal groups (NTILE)
--      by total transaction volume and see how much of the money each group handles.
WITH account_volume AS (
    SELECT account_id,
           SUM(amount) AS total_volume
    FROM bank.transactions
    GROUP BY account_id
),
deciles AS (
    SELECT account_id,
           total_volume,
           NTILE(10) OVER (ORDER BY total_volume DESC) AS decile      -- 1 = busiest 10% of accounts
    FROM account_volume
)
SELECT decile,
       COUNT(*)                                                                  AS accounts,
       SUM(total_volume)                                                         AS volume,
       ROUND(100.0 * SUM(total_volume) / SUM(SUM(total_volume)) OVER (), 1)      AS pct_of_total_volume,
       ROUND(100.0 * SUM(SUM(total_volume)) OVER (ORDER BY decile)
                   / SUM(SUM(total_volume)) OVER (), 1)                          AS cumulative_pct
FROM deciles
GROUP BY decile
ORDER BY decile;

-- Q18. How did lending grow over time? Monthly loans with running totals (SUM ... OVER).
WITH monthly_loans AS (
    SELECT date_trunc('month', loan_date)::date AS loan_month,
           COUNT(*)                             AS loans,
           SUM(amount)                          AS amount_lent
    FROM bank.loan
    GROUP BY date_trunc('month', loan_date)
)
SELECT loan_month,
       loans,
       amount_lent,
       SUM(loans)       OVER (ORDER BY loan_month) AS cumulative_loans,
       SUM(amount_lent) OVER (ORDER BY loan_month) AS cumulative_amount_lent
FROM monthly_loans
ORDER BY loan_month;

-- Q19. Do borrowers who go bad have weaker cash inflow BEFORE the loan?
--      For each loan: total credits in the 6 months before the loan date, divided by 6.
--      Only loans taken at least 6 months after the account was opened are included,
--      so every loan has a full 6 months of history.
WITH loan_base AS (
    SELECT l.loan_id,
           l.account_id,
           l.loan_date,
           CASE WHEN l.status IN ('B', 'D') THEN 'bad' ELSE 'good' END AS loan_quality
    FROM bank.loan l
    JOIN bank.account a ON a.account_id = l.account_id
    WHERE l.loan_date >= a.opened_date + INTERVAL '6 months'
),
pre_loan AS (
    SELECT lb.loan_id,
           lb.loan_quality,
           COALESCE(SUM(t.amount), 0) / 6.0 AS avg_monthly_inflow
    FROM loan_base lb
    LEFT JOIN bank.transactions t
           ON  t.account_id = lb.account_id
           AND t.trans_type = 'credit'
           AND t.trans_date >= lb.loan_date - INTERVAL '6 months'
           AND t.trans_date <  lb.loan_date
    GROUP BY lb.loan_id, lb.loan_quality
)
SELECT loan_quality,
       COUNT(*)                                                           AS loans,
       ROUND(AVG(avg_monthly_inflow))                                     AS avg_monthly_inflow,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY avg_monthly_inflow)::numeric) AS median_monthly_inflow
FROM pre_loan
GROUP BY loan_quality
ORDER BY loan_quality;

-- Q20. Inside each region, which districts have the highest bad-loan rate? (RANK with PARTITION BY)
--      Districts with fewer than 8 loans are ignored, because rates on tiny samples are unreliable.
WITH district_risk AS (
    SELECT d.region,
           d.district_name,
           COUNT(*)                                                                    AS loans,
           COUNT(*) FILTER (WHERE l.status IN ('B', 'D'))                              AS bad_loans,
           ROUND(100.0 * COUNT(*) FILTER (WHERE l.status IN ('B', 'D')) / COUNT(*), 1) AS bad_rate_pct
    FROM bank.loan l
    JOIN bank.account  a ON a.account_id  = l.account_id
    JOIN bank.district d ON d.district_id = a.district_id
    GROUP BY d.region, d.district_name
    HAVING COUNT(*) >= 8
),
ranked AS (
    SELECT region,
           district_name,
           loans,
           bad_loans,
           bad_rate_pct,
           RANK() OVER (PARTITION BY region ORDER BY bad_rate_pct DESC) AS rank_in_region
    FROM district_risk
)
SELECT region,
       rank_in_region,
       district_name,
       loans,
       bad_loans,
       bad_rate_pct
FROM ranked
WHERE rank_in_region <= 2
ORDER BY region, rank_in_region;

-- Q21. Does the age of the account at loan time matter?
--      Follow-up to Q19: the loans that Q19 left out were all on accounts younger than 6 months.
SELECT CASE WHEN l.loan_date < a.opened_date + INTERVAL '6 months'  THEN '1: under 6 months'
            WHEN l.loan_date < a.opened_date + INTERVAL '12 months' THEN '2: 6-12 months'
            WHEN l.loan_date < a.opened_date + INTERVAL '24 months' THEN '3: 1-2 years'
            ELSE                                                         '4: over 2 years'
       END                                                                         AS account_age_at_loan,
       COUNT(*)                                                                    AS loans,
       COUNT(*) FILTER (WHERE l.status IN ('B', 'D'))                              AS bad_loans,
       ROUND(100.0 * COUNT(*) FILTER (WHERE l.status IN ('B', 'D')) / COUNT(*), 1) AS bad_rate_pct
FROM bank.loan l
JOIN bank.account a ON a.account_id = l.account_id
GROUP BY account_age_at_loan
ORDER BY account_age_at_loan;