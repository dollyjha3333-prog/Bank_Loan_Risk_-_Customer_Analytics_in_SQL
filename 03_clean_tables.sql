-- 03_clean_tables.sql
-- Step 3: build the clean, typed tables in schema "bank" from the raw text tables.
-- Cleaning done here:
--   * dates stored as YYMMDD text  -> real DATE values (all data is from the 1900s)
--   * client birth_number          -> birth_date + gender (women have 50 added to the month)
--   * '?' and empty strings        -> NULL
--   * Czech codes                  -> readable English labels
--   * primary keys and foreign keys added so the tables are properly linked

-- ---------------------------------------------------------------- district
CREATE TABLE bank.district (
    district_id               INT PRIMARY KEY,
    district_name             TEXT,
    region                    TEXT,
    inhabitants               INT,
    municipalities_lt_500     INT,
    municipalities_500_1999   INT,
    municipalities_2000_9999  INT,
    municipalities_ge_10000   INT,
    cities                    INT,
    urban_ratio_pct           NUMERIC,
    avg_salary                INT,
    unemployment_95           NUMERIC,
    unemployment_96           NUMERIC,
    entrepreneurs_per_1000    INT,
    crimes_95                 INT,
    crimes_96                 INT
);

INSERT INTO bank.district
SELECT a1::INT, a2, a3, a4::INT, a5::INT, a6::INT, a7::INT, a8::INT, a9::INT,
       a10::NUMERIC, a11::INT,
       NULLIF(a12, '?')::NUMERIC, NULLIF(a13, '?')::NUMERIC,
       a14::INT, NULLIF(a15, '?')::INT, NULLIF(a16, '?')::INT
FROM raw.district;

-- ----------------------------------------------------------------- account
CREATE TABLE bank.account (
    account_id           INT PRIMARY KEY,
    district_id          INT NOT NULL REFERENCES bank.district (district_id),
    statement_frequency  TEXT,
    opened_date          DATE
);

INSERT INTO bank.account
SELECT account_id::INT,
       district_id::INT,
       CASE frequency
            WHEN 'POPLATEK MESICNE'    THEN 'monthly'
            WHEN 'POPLATEK TYDNE'      THEN 'weekly'
            WHEN 'POPLATEK PO OBRATU'  THEN 'after transaction'
            ELSE frequency
       END,
       to_date('19' || dt, 'YYYYMMDD')
FROM raw.account;

-- ------------------------------------------------------------------ client
CREATE TABLE bank.client (
    client_id    INT PRIMARY KEY,
    gender       CHAR(1),
    birth_date   DATE,
    district_id  INT NOT NULL REFERENCES bank.district (district_id)
);

INSERT INTO bank.client
SELECT client_id::INT,
       CASE WHEN substr(birth_number, 3, 2)::INT > 50 THEN 'F' ELSE 'M' END,
       to_date(
           '19' || substr(birth_number, 1, 2)
                || lpad((substr(birth_number, 3, 2)::INT
                         - CASE WHEN substr(birth_number, 3, 2)::INT > 50 THEN 50 ELSE 0 END)::TEXT, 2, '0')
                || substr(birth_number, 5, 2),
           'YYYYMMDD'),
       district_id::INT
FROM raw.client;

-- -------------------------------------------------------------------- disp
CREATE TABLE bank.disp (
    disp_id     INT PRIMARY KEY,
    client_id   INT NOT NULL REFERENCES bank.client (client_id),
    account_id  INT NOT NULL REFERENCES bank.account (account_id),
    disp_type   TEXT
);

INSERT INTO bank.disp
SELECT disp_id::INT, client_id::INT, account_id::INT, disp_type
FROM raw.disp;

-- -------------------------------------------------------------------- card
CREATE TABLE bank.card (
    card_id      INT PRIMARY KEY,
    disp_id      INT NOT NULL REFERENCES bank.disp (disp_id),
    card_type    TEXT,
    issued_date  DATE
);

INSERT INTO bank.card
SELECT card_id::INT, disp_id::INT, card_type,
       to_date('19' || left(issued, 6), 'YYYYMMDD')
FROM raw.card;

-- -------------------------------------------------------------------- loan
CREATE TABLE bank.loan (
    loan_id             INT PRIMARY KEY,
    account_id          INT NOT NULL REFERENCES bank.account (account_id),
    loan_date           DATE,
    amount              NUMERIC(12,2),
    duration_months     INT,
    monthly_payment     NUMERIC(12,2),
    status              CHAR(1),
    status_description  TEXT
);

INSERT INTO bank.loan
SELECT loan_id::INT, account_id::INT,
       to_date('19' || dt, 'YYYYMMDD'),
       amount::NUMERIC, duration::INT, payments::NUMERIC,
       status,
       CASE status
            WHEN 'A' THEN 'finished - paid'
            WHEN 'B' THEN 'finished - not paid'
            WHEN 'C' THEN 'running - OK'
            WHEN 'D' THEN 'running - in debt'
       END
FROM raw.loan;

-- ------------------------------------------------------------------ orders
CREATE TABLE bank.orders (
    order_id    INT PRIMARY KEY,
    account_id  INT NOT NULL REFERENCES bank.account (account_id),
    bank_to     TEXT,
    account_to  TEXT,
    amount      NUMERIC(12,2),
    k_symbol    TEXT
);

INSERT INTO bank.orders
SELECT order_id::INT, account_id::INT, bank_to, account_to, amount::NUMERIC,
       NULLIF(trim(k_symbol), '')
FROM raw.orders;

-- ------------------------------------------------------------ transactions
CREATE TABLE bank.transactions (
    trans_id         INT PRIMARY KEY,
    account_id       INT NOT NULL REFERENCES bank.account (account_id),
    trans_date       DATE,
    trans_type       TEXT,
    operation        TEXT,
    amount           NUMERIC(12,2),
    balance          NUMERIC(12,2),
    k_symbol         TEXT,
    partner_bank     TEXT,
    partner_account  TEXT
);

INSERT INTO bank.transactions
SELECT trans_id::INT,
       account_id::INT,
       to_date('19' || dt, 'YYYYMMDD'),
       CASE trans_type
            WHEN 'PRIJEM' THEN 'credit'
            WHEN 'VYDAJ'  THEN 'withdrawal'
            WHEN 'VYBER'  THEN 'withdrawal'   -- a few rows use the cash-withdrawal code here
            ELSE trans_type
       END,
       CASE NULLIF(trim(operation), '')          -- empty text becomes NULL first
            WHEN 'VKLAD'          THEN 'cash credit'
            WHEN 'PREVOD Z UCTU'  THEN 'incoming transfer'
            WHEN 'VYBER'          THEN 'cash withdrawal'
            WHEN 'PREVOD NA UCET' THEN 'outgoing transfer'
            WHEN 'VYBER KARTOU'   THEN 'card withdrawal'
            ELSE NULLIF(trim(operation), '')
       END,
       amount::NUMERIC,
       balance::NUMERIC,
       NULLIF(trim(k_symbol), ''),
       NULLIF(trim(bank), ''),
       NULLIF(trim(account), '')
FROM raw.trans;

-- ------------------------------------------------------------------- check
ANALYZE;

SELECT 'district' AS table_name, COUNT(*) AS row_count FROM bank.district
UNION ALL SELECT 'account',      COUNT(*) FROM bank.account
UNION ALL SELECT 'client',       COUNT(*) FROM bank.client
UNION ALL SELECT 'disp',         COUNT(*) FROM bank.disp
UNION ALL SELECT 'card',         COUNT(*) FROM bank.card
UNION ALL SELECT 'loan',         COUNT(*) FROM bank.loan
UNION ALL SELECT 'orders',       COUNT(*) FROM bank.orders
UNION ALL SELECT 'transactions', COUNT(*) FROM bank.transactions;