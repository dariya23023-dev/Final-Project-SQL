CREATE DATABASE Customers_tarnsactions;
UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE customers MODIFY Age INT NULL;



SELECT * FROM transactions;

CREATE TABLE transactions
(date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL (10,3),
Sum_payment DECIMAL (10,2));


LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions_info.xlsx - TRANSACTIONS.csv"
INTO TABLE transactions 
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS; 

SHOW VARIABLES LIKE 'secure_file_priv';

#1
WITH period AS (
    SELECT 
        DATE('2015-06-01') AS start_date,
        DATE('2016-06-01') AS end_date
),
filtered_tx AS (
    SELECT 
        t.ID_client,
        DATE_FORMAT(t.date_new, '%Y-%m') AS ym,
        t.Sum_payment,
        t.Id_check
    FROM transactions t
    CROSS JOIN period p
    WHERE t.date_new >= p.start_date 
      AND t.date_new <  p.end_date
),
monthly_activity AS (
    SELECT 
        ID_client,
        ym,
        COUNT(*) AS operations_in_month,
        SUM(Sum_payment) AS sum_in_month
    FROM filtered_tx
    GROUP BY ID_client, ym
),
clients_full_year AS (
    SELECT 
        ID_client
    FROM monthly_activity
    GROUP BY ID_client
    HAVING COUNT(DISTINCT ym) = 12 
)
SELECT 
    c.ID_client,
    SUM(f.Sum_payment) / COUNT(f.Id_check) AS avg_check,
    SUM(f.Sum_payment) / 12 AS avg_monthly_sum,
    COUNT(f.Id_check) AS total_operations

FROM clients_full_year fy
JOIN filtered_tx f ON fy.ID_client = f.ID_client
JOIN customers c ON fy.ID_client = c.Id_client
GROUP BY c.ID_client
ORDER BY c.ID_client;


#2
SELECT
    t.ID_client,
    DATE_FORMAT(t.date_new, '%Y-%m') AS month,
    SUM(t.Sum_payment) / COUNT(t.Id_check) AS avg_check_month,
    COUNT(t.Id_check) AS operations_per_month,
    SUM(t.Sum_payment) AS month_sum

FROM transactions t
WHERE t.date_new >= '2015-06-01'
  AND t.date_new <  '2016-06-01'
GROUP BY 
    t.ID_client,
    DATE_FORMAT(t.date_new, '%Y-%m')
ORDER BY 
    t.ID_client,
    month;
    
    
    WITH monthly_ops AS (
    SELECT
        ID_client,
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(*) AS ops_in_month
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
)
SELECT
    ID_client,
    AVG(ops_in_month) AS avg_operations_per_month
FROM monthly_ops
GROUP BY ID_client
ORDER BY ID_client;

WITH monthly_active_clients AS (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(DISTINCT ID_client) AS active_clients
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
)
SELECT
    AVG(active_clients) AS avg_active_clients_per_month
FROM monthly_active_clients;

WITH yearly_summary AS (
    SELECT
        ID_client,
        COUNT(*) AS ops_per_client_year,
        SUM(Sum_payment) AS sum_per_client_year
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY ID_client
),
total_year AS (
    SELECT
        COUNT(*) AS total_ops_year,
        SUM(Sum_payment) AS total_sum_year
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
),
monthly_summary AS (
    SELECT
        ID_client,
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(*) AS ops_in_month,
        SUM(Sum_payment) AS sum_in_month
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
),
monthly_total AS (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        SUM(Sum_payment) AS total_sum_month
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
)
SELECT
    y.ID_client,
    y.ops_per_client_year,
    ROUND(y.ops_per_client_year / t.total_ops_year * 100, 2) AS share_ops_year_pct,
    
    m.month,
    m.sum_in_month,
    ROUND(m.sum_in_month / mt.total_sum_month * 100, 2) AS share_sum_month_pct

FROM yearly_summary y
CROSS JOIN total_year t
JOIN monthly_summary m ON y.ID_client = m.ID_client
JOIN monthly_total mt ON m.month = mt.month
ORDER BY y.ID_client, m.month;



WITH monthly_gender AS (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS month,
        c.Gender,
        COUNT(DISTINCT t.ID_client) AS clients_count,
        SUM(t.Sum_payment) AS sum_payment_gender
    FROM transactions t
    JOIN customers c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(t.date_new, '%Y-%m'), c.Gender
),
monthly_total AS (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(DISTINCT ID_client) AS total_clients,
        SUM(Sum_payment) AS total_sum_month
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
)
SELECT
    mg.month,
    mg.Gender,
    mg.clients_count,
    ROUND(mg.clients_count * 100 / mt.total_clients, 2) AS clients_share_pct,
    mg.sum_payment_gender,
    ROUND(mg.sum_payment_gender * 100 / mt.total_sum_month, 2) AS sum_share_pct
FROM monthly_gender mg
JOIN monthly_total mt ON mg.month = mt.month
ORDER BY mg.month, mg.Gender;


#3

WITH client_age_group AS (
    SELECT
        Id_client,
        CASE
            WHEN Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(Age/10)*10, '-', FLOOR(Age/10)*10 + 9)
        END AS age_group
    FROM customers
),
transactions_with_age AS (
    SELECT
        t.ID_client,
        cag.age_group,
        t.Sum_payment,
        t.date_new
    FROM transactions t
    JOIN client_age_group cag ON t.ID_client = cag.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
),
age_group_total AS (
    SELECT
        age_group,
        COUNT(*) AS total_operations,
        SUM(Sum_payment) AS total_sum
    FROM transactions_with_age
    GROUP BY age_group
),
quarterly AS (
    SELECT
        age_group,
        CONCAT(YEAR(date_new), '-Q', QUARTER(date_new)) AS quarter,
        COUNT(*) AS operations_q,
        SUM(Sum_payment) AS sum_q
    FROM transactions_with_age
    GROUP BY age_group, quarter
),
quarterly_total AS (
    SELECT
        CONCAT(YEAR(date_new), '-Q', QUARTER(date_new)) AS quarter,
        COUNT(*) AS total_operations_q,
        SUM(Sum_payment) AS total_sum_q
    FROM transactions_with_age
    GROUP BY quarter
)
SELECT
    q.age_group,
    q.quarter,
    q.operations_q,
    ROUND(q.operations_q * 100 / qt.total_operations_q, 2) AS operations_share_pct,
    q.sum_q,
    ROUND(q.sum_q * 100 / qt.total_sum_q, 2) AS sum_share_pct
FROM quarterly q
JOIN quarterly_total qt ON q.quarter = qt.quarter
ORDER BY q.age_group, q.quarter;