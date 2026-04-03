SELECT * FROM customers;
SELECT * FROM transactions;

ALTER TABLE customers 
ADD PRIMARY KEY (id_client);

ALTER TABLE transactions 
ADD CONSTRAINT fk_customer_transactions
FOREIGN KEY (ID_client) REFERENCES customers(id_client);

#1.список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, 
-- средний чек за период с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период
SELECT 
    ID_client,
    AVG(sum_payment) AS avg_check,
    SUM(sum_payment) / 12 AS avg_month,
    COUNT(Id_check) AS total_operations
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY ID_client
HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12;

#2. средняя сумма чека в месяц; среднее количество операций в месяц; среднее количество клиентов, которые совершали операции;
# долю от общего количества операций за год и долю в месяц от общей суммы операций; вывести % соотношение M/F/NA в каждом месяце с их долей затрат;
SELECT 
    DATE_FORMAT(date_new, '%Y-%m') AS month_id,
    SUM(Sum_payment) / COUNT(Id_check) AS avg_check_monthly, 
    COUNT(Id_check) / COUNT(DISTINCT ID_client) AS avg_oper_per_client, 
    COUNT(DISTINCT ID_client) AS active_clients 
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY month_id
ORDER BY month_id;

SELECT 
    DATE_FORMAT(date_new, '%Y-%m') AS month_id,
    (COUNT(Id_check) / (SELECT COUNT(*) FROM transactions WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01')) * 100 AS share_oper,
    (SUM(Sum_payment) / (SELECT SUM(Sum_payment) FROM transactions WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01')) * 100 AS share_sum
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY month_id;

SELECT 
    DATE_FORMAT(t.date_new, '%Y-%m') AS month_id,
    COUNT(CASE WHEN c.Gender = 'M' THEN 1 END) * 100.0 / COUNT(t.Id_check) AS M_oper,
    COUNT(CASE WHEN c.Gender = 'F' THEN 1 END) * 100.0 / COUNT(t.Id_check) AS F_oper,
    COUNT(CASE WHEN c.Gender IS NULL THEN 1 END) * 100.0 / COUNT(t.Id_check) AS NA_oper,
    SUM(CASE WHEN c.Gender = 'M' THEN t.Sum_payment ELSE 0 END) * 100.0 / SUM(t.Sum_payment) AS M_spend,
    SUM(CASE WHEN c.Gender = 'F' THEN t.Sum_payment ELSE 0 END) * 100.0 / SUM(t.Sum_payment) AS F_spend,
    SUM(CASE WHEN c.Gender IS NULL THEN t.Sum_payment ELSE 0 END) * 100.0 / SUM(t.Sum_payment) AS NA_spend
FROM transactions t
LEFT JOIN customers c ON t.ID_client = c.id_client
WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
GROUP BY month_id
ORDER BY month_id;

#3. Возрастные группы клиентов с шагом 10 лет и отдельно клиентов, 
#у которых нет данной информации, с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.

SELECT 
    CASE 
        WHEN Age IS NULL THEN 'Нет данных'
        ELSE CONCAT(FLOOR(Age / 10) * 10, '-', (FLOOR(Age / 10) * 10) + 9)
    END AS age_group,
    SUM(t.Sum_payment) AS total_sum,
    COUNT(t.Id_check) AS total_operations
FROM transactions t
LEFT JOIN customers c ON t.ID_client = c.id_client
WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
GROUP BY age_group
ORDER BY (CASE WHEN age_group = 'Нет данных' THEN 1 ELSE 0 END), age_group;

-----------------

WITH QuarterlyBase AS (
    SELECT 
        CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS quarter_id,
        CASE 
            WHEN c.Age IS NULL THEN 'Нет данных'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', (FLOOR(c.Age / 10) * 10) + 9)
        END AS age_group,
        SUM(t.Sum_payment) AS q_sum,
        COUNT(t.Id_check) AS q_oper,
        COUNT(DISTINCT t.ID_client) AS clients
    FROM transactions t
    LEFT JOIN customers c ON t.ID_client = c.id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
    GROUP BY quarter_id, age_group
),
QuarterlyTotals AS (
    SELECT 
        quarter_id,
        SUM(q_sum) AS total_q_sum,
        SUM(q_oper) AS total_q_oper
    FROM QuarterlyBase
    GROUP BY quarter_id
)
SELECT 
    b.quarter_id,
    b.age_group,
    b.q_sum / b.q_oper AS avg_check,          
    b.q_oper / b.clients AS avg_oper_per_client, 
    (b.q_sum / t.total_q_sum) * 100 AS pct_of_quarter_spend, 
    (b.q_oper / t.total_q_oper) * 100 AS pct_of_quarter_oper   
FROM QuarterlyBase b
JOIN QuarterlyTotals t ON b.quarter_id = t.quarter_id
ORDER BY b.quarter_id, (CASE WHEN b.age_group = 'Нет данных' THEN 1 ELSE 0 END), b.age_group;