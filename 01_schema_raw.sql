-- 01_schema_raw.sql
-- Step 1: create two schemas.
--   raw  = landing area: every column is TEXT, exactly as it appears in the CSV files
--   bank = clean area: proper data types, primary keys, foreign keys (built in step 3)

DROP SCHEMA IF EXISTS raw CASCADE;
DROP SCHEMA IF EXISTS bank CASCADE;
CREATE SCHEMA raw;
CREATE SCHEMA bank;

CREATE TABLE raw.account  (account_id text, district_id text, frequency text, dt text);
CREATE TABLE raw.card     (card_id text, disp_id text, card_type text, issued text);
CREATE TABLE raw.client   (client_id text, birth_number text, district_id text);
CREATE TABLE raw.disp     (disp_id text, client_id text, account_id text, disp_type text);
CREATE TABLE raw.district (a1 text, a2 text, a3 text, a4 text, a5 text, a6 text, a7 text, a8 text,
                           a9 text, a10 text, a11 text, a12 text, a13 text, a14 text, a15 text, a16 text);
CREATE TABLE raw.loan     (loan_id text, account_id text, dt text, amount text, duration text,
                           payments text, status text);
CREATE TABLE raw.orders   (order_id text, account_id text, bank_to text, account_to text,
                           amount text, k_symbol text);
CREATE TABLE raw.trans    (trans_id text, account_id text, dt text, trans_type text, operation text,
                           amount text, balance text, k_symbol text, bank text, account text);