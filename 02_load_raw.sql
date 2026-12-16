-- 02_load_raw.sql
-- Step 2: load the 8 CSV files into the raw tables.
-- The files use ';' as the separator and have a header row.
-- \copy is a psql command, so this file is run with psql (see README), not from SQLTools.

\echo Loading raw tables...
\copy raw.district FROM 'data/district.csv' WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.account  FROM 'data/account.csv'  WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.client   FROM 'data/client.csv'   WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.disp     FROM 'data/disp.csv'     WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.card     FROM 'data/card.csv'     WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.loan     FROM 'data/loan.csv'     WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.orders   FROM 'data/order.csv'    WITH (FORMAT csv, HEADER true, DELIMITER ';')
\copy raw.trans    FROM 'data/trans.csv'    WITH (FORMAT csv, HEADER true, DELIMITER ';')
\echo Raw load finished.