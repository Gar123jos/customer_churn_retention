-- SET GLOBAL local_infile = 1;
-- CREATE DATABASE customer_churn;
USE customer_churn;


-- 1. Accounts (500 rows)
-- CREATE TABLE accounts (
--     account_id VARCHAR(20) PRIMARY KEY,
--     account_name VARCHAR(100),
--     industry VARCHAR(50),
--     country VARCHAR(10),
--     signup_date DATE,
--     referral_source VARCHAR(50),
--     plan_tier VARCHAR(50),
--     seats INT,
--     is_trial BOOLEAN,
--     churn_flag BOOLEAN
-- );

-- 2. Subscriptions (5,000 rows)
-- CREATE TABLE subscriptions (
--     subscription_id VARCHAR(20) PRIMARY KEY,
--     account_id VARCHAR(20),
--     start_date DATE,
--     end_date DATE NULL,
--     plan_tier VARCHAR(50),
--     seats INT,
--     mrr_amount INT,
--     arr_amount INT,
--     is_trial BOOLEAN,
--     upgrade_flag BOOLEAN,
--     downgrade_flag BOOLEAN,
--     churn_flag BOOLEAN,
--     billing_frequency VARCHAR(20),
--     auto_renew_flag BOOLEAN,
--     FOREIGN KEY (account_id) REFERENCES accounts(account_id)
-- );

-- 3. Churn Events (600 rows)
-- CREATE TABLE churn_events (
--     churn_event_id VARCHAR(20) PRIMARY KEY,
--     account_id VARCHAR(20),
--     churn_date DATE,
--     reason_code VARCHAR(50),
--     refund_amount_usd DECIMAL(10, 2),
--     preceding_upgrade_flag BOOLEAN,
--     preceding_downgrade_flag BOOLEAN,
--     is_reactivation BOOLEAN,
--     feedback_text TEXT,
--     FOREIGN KEY (account_id) REFERENCES accounts(account_id)
-- );

-- 4. Feature Usage (25,000 rows)
-- CREATE TABLE feature_usage (
--     usage_id VARCHAR(20) PRIMARY KEY,
--     subscription_id VARCHAR(20),
--     usage_date DATE,
--     feature_name VARCHAR(50),
--     usage_count INT,
--     usage_duration_secs INT,
--     error_count INT,
--     is_beta_feature BOOLEAN,
--     FOREIGN KEY (subscription_id) REFERENCES subscriptions(subscription_id)
-- );

-- 5. Support Tickets (2,000 rows)
-- CREATE TABLE support_tickets (
--     ticket_id VARCHAR(20) PRIMARY KEY,
--     account_id VARCHAR(20),
--     submitted_at DATE,
--     closed_at DATE,
--     resolution_time_hours INT,
--     priority VARCHAR(20),
--     first_response_time_minutes INT,
--     satisfaction_score INT,
--     escalation_flag BOOLEAN,
--     FOREIGN KEY (account_id) REFERENCES accounts(account_id)
-- );

-- 1. Load accounts1.csv
-- LOAD DATA LOCAL INFILE "C:/Users/joshi/Downloads/accounts1.csv"
-- INTO TABLE accounts
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n'
-- IGNORE 1 ROWS
-- (account_id, account_name, industry, country, signup_date, referral_source, plan_tier, seats, @is_trial, @churn_flag)
-- SET
--     is_trial = (LOWER(TRIM(@is_trial)) = 'true'),
--     churn_flag = (LOWER(TRIM(@churn_flag)) = 'true');


-- 2. Load subscriptions4.csv (converts DD-MM-YYYY dates & blank end_date to NULL)
-- LOAD DATA LOCAL INFILE "C:/Users/joshi/Downloads/subscriptions4.csv"
-- INTO TABLE subscriptions
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n'
-- IGNORE 1 ROWS
-- (subscription_id, account_id, @start_date, @end_date, plan_tier, seats, mrr_amount, arr_amount, @is_trial, @upgrade_flag, @downgrade_flag, @churn_flag, billing_frequency, @auto_renew_flag)
-- SET
--     start_date = STR_TO_DATE(@start_date, '%d-%m-%Y'),
--     end_date = IF(TRIM(@end_date) = '', NULL, STR_TO_DATE(@end_date, '%d-%m-%Y')),
--     is_trial = (LOWER(TRIM(@is_trial)) = 'true'),
--     upgrade_flag = (LOWER(TRIM(@upgrade_flag)) = 'true'),
--     downgrade_flag = (LOWER(TRIM(@downgrade_flag)) = 'true'),
--     churn_flag = (LOWER(TRIM(@churn_flag)) = 'true'),
--     auto_renew_flag = (LOWER(TRIM(@auto_renew_flag)) = 'true');

-- 3. Load churnevent2.csv (converts DD-MM-YYYY dates)
-- LOAD DATA LOCAL INFILE "C:/Users/joshi/Downloads/churnevent2.csv"
-- INTO TABLE churn_events
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n'
-- IGNORE 1 ROWS
-- (churn_event_id, account_id, @churn_date, reason_code, refund_amount_usd, @preceding_upgrade_flag, @preceding_downgrade_flag, @is_reactivation, feedback_text)
-- SET
--     churn_date = STR_TO_DATE(@churn_date, '%d-%m-%Y'),
--     preceding_upgrade_flag = (LOWER(TRIM(@preceding_upgrade_flag)) = 'true'),
--     preceding_downgrade_flag = (LOWER(TRIM(@preceding_downgrade_flag)) = 'true'),
--     is_reactivation = (LOWER(TRIM(@is_reactivation)) = 'true');

-- 4. Load featureuage3.csv (converts DD-MM-YYYY dates)
-- LOAD DATA LOCAL INFILE "C:/Users/joshi/Downloads/featureuage3.csv"
-- INTO TABLE feature_usage
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n'
-- IGNORE 1 ROWS
-- (usage_id, subscription_id, @usage_date, feature_name, usage_count, usage_duration_secs, error_count, @is_beta_feature)
-- SET
--     usage_date = STR_TO_DATE(@usage_date, '%d-%m-%Y'),
--     is_beta_feature = (LOWER(TRIM(@is_beta_feature)) = 'true');

-- 5. Load supportticket5.csv
-- LOAD DATA LOCAL INFILE "C:/Users/joshi/Downloads/supportticket5.csv"
-- INTO TABLE support_tickets
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n'
-- IGNORE 1 ROWS
-- (ticket_id, account_id, submitted_at, closed_at, resolution_time_hours, priority, first_response_time_minutes, satisfaction_score, @escalation_flag)
-- SET
--     escalation_flag = (LOWER(TRIM(@escalation_flag)) = 'true');

-- SELECT 'accounts' AS table_name, COUNT(*) AS row_count FROM accounts
-- UNION ALL SELECT 'subscriptions', COUNT(*) FROM subscriptions
-- UNION ALL SELECT 'churn_events', COUNT(*) FROM churn_events
-- UNION ALL SELECT 'feature_usage', COUNT(*) FROM feature_usage
-- UNION ALL SELECT 'support_tickets', COUNT(*) FROM support_tickets;

-- Exploratory Data Analysis

-- 1. Monthly Churn & MRR Lost (CTEs + Date Truncation)

-- WITH monthly_churn AS (
--     SELECT 
--         DATE_FORMAT(c.churn_date, '%Y-%m-01') AS churn_month,
--         COUNT(DISTINCT c.account_id) AS churned_accounts,
--         SUM(s.mrr_amount) AS mrr_lost
--     FROM churn_events c
--     JOIN subscriptions s 
--         ON c.account_id = s.account_id
--     GROUP BY DATE_FORMAT(c.churn_date, '%Y-%m-01')
-- )
-- SELECT 
--     churn_month,
--     churned_accounts,
--     mrr_lost,
--     SUM(mrr_lost) OVER (ORDER BY churn_month) AS cumulative_mrr_lost
-- FROM monthly_churn
-- ORDER BY churn_month;

-- 2. Churn Rate by Plan Tier & Industry

-- SELECT 
--     plan_tier,
--     industry,
--     COUNT(account_id) AS total_accounts,
--     SUM(CASE WHEN churn_flag = TRUE THEN 1 ELSE 0 END) AS churned_accounts,
--     ROUND(
--         100.0 * SUM(CASE WHEN churn_flag = TRUE THEN 1 ELSE 0 END) / COUNT(account_id), 
--         2
--     ) AS churn_rate_pct
-- FROM accounts
-- GROUP BY plan_tier, industry
-- ORDER BY churn_rate_pct DESC;

-- 3. Do Support Issues Correlate with Churn?

-- SELECT 
--     a.churn_flag,
--     COUNT(DISTINCT a.account_id) AS account_count,
--     ROUND(AVG(t.resolution_time_hours), 2) AS avg_resolution_hrs,
--     ROUND(AVG(t.satisfaction_score), 2) AS avg_csat,
--     SUM(CASE WHEN t.escalation_flag = TRUE THEN 1 ELSE 0 END) AS total_escalations
-- FROM accounts a
-- LEFT JOIN support_tickets t 
--     ON a.account_id = t.account_id
-- GROUP BY a.churn_flag;


-- Build the Master Analytical View (Feature Engineering)
-- CREATE OR REPLACE VIEW vw_customer_churn_features AS

-- WITH sub_metrics AS (
--     SELECT 
--         account_id,
--         MAX(mrr_amount) AS current_mrr,
--         MAX(seats) AS total_seats,
--         MAX(CASE WHEN upgrade_flag = TRUE THEN 1 ELSE 0 END) AS has_upgraded,
--         MAX(CASE WHEN downgrade_flag = TRUE THEN 1 ELSE 0 END) AS has_downgraded,
--         MAX(CASE WHEN auto_renew_flag = TRUE THEN 1 ELSE 0 END) AS is_auto_renew
--     FROM subscriptions
--     GROUP BY account_id
-- ),

-- usage_metrics AS (
--     SELECT 
--         s.account_id,
--         COUNT(DISTINCT f.usage_date) AS total_active_days,
--         SUM(f.usage_count) AS total_feature_uses,
--         ROUND(AVG(f.usage_duration_secs), 2) AS avg_session_duration_secs,
--         SUM(f.error_count) AS total_errors_encountered
--     FROM feature_usage f
--     JOIN subscriptions s 
--         ON f.subscription_id = s.subscription_id
--     GROUP BY s.account_id
-- ),

-- support_metrics AS (
--     SELECT 
--         account_id,
--         COUNT(ticket_id) AS total_tickets,
--         SUM(CASE WHEN closed_at IS NULL THEN 1 ELSE 0 END) AS open_tickets,
--         ROUND(AVG(resolution_time_hours), 2) AS avg_resolution_hours,
--         ROUND(AVG(satisfaction_score), 2) AS avg_csat_score,
--         SUM(CASE WHEN escalation_flag = TRUE THEN 1 ELSE 0 END) AS escalated_tickets
--     FROM support_tickets
--     GROUP BY account_id
-- )

-- SELECT 
--     a.account_id,
--     a.industry,
--     a.country,
--     a.plan_tier,
--     a.signup_date,
--     -- Tenure in days (using current date or max dataset date)
-- 	DATEDIFF(CURDATE(), a.signup_date) AS account_age_days,
--     COALESCE(sub.current_mrr, 0) AS current_mrr,
--     COALESCE(sub.total_seats, 0) AS total_seats,
--     COALESCE(sub.has_upgraded, 0) AS has_upgraded,
--     COALESCE(sub.has_downgraded, 0) AS has_downgraded,
--     COALESCE(sub.is_auto_renew, 0) AS is_auto_renew,
--     COALESCE(u.total_active_days, 0) AS total_active_days,
--     COALESCE(u.total_feature_uses, 0) AS total_feature_uses,
--     COALESCE(u.avg_session_duration_secs, 0) AS avg_session_duration_secs,
--     COALESCE(u.total_errors_encountered, 0) AS total_errors_encountered,
--     COALESCE(sup.total_tickets, 0) AS total_tickets,
--     COALESCE(sup.open_tickets, 0) AS open_tickets,
--     sup.avg_resolution_hours, -- Keep NULL if no tickets were ever filed
--     sup.avg_csat_score,       -- Keep NULL so 0 doesn't skew satisfaction averages
--     COALESCE(sup.escalated_tickets, 0) AS escalated_tickets,
--     -- Target Variable for Python ML
--     CASE WHEN a.churn_flag = TRUE THEN 1 ELSE 0 END AS is_churned
-- FROM accounts a
-- LEFT JOIN sub_metrics sub ON a.account_id = sub.account_id
-- LEFT JOIN usage_metrics u ON a.account_id = u.account_id
-- LEFT JOIN support_metrics sup ON a.account_id = sup.account_id;

-- SELECT * FROM vw_customer_churn_features;

-- 1. Row count of the view should match the accounts table exactly
-- SELECT 
--     (SELECT COUNT(*) FROM accounts) AS raw_accounts_count,
--     (SELECT COUNT(*) FROM vw_customer_churn_features) AS view_count,
--     (SELECT COUNT(DISTINCT account_id) FROM vw_customer_churn_features) AS unique_view_accounts;

-- 2. Check class balance (how many churned vs. active)
-- SELECT 
--     is_churned, 
--     COUNT(*) AS customer_count,
--     ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 2) AS pct_share
-- FROM vw_customer_churn_features
-- GROUP BY is_churned;

SELECT * FROM scored_active_customers;



