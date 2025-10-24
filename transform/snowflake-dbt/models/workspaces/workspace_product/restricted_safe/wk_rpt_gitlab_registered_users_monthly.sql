{{ config(
    materialized='table',
    tags=["mnpi_exception", "product"]
) }}

{{ simple_cte([
    ('mart_ping_instance', 'mart_ping_instance'),
    ('mart_arr', 'mart_arr'),
    ('dim_date', 'dim_date'),
    ('fct_ping_instance_anomalous_users', 'fct_ping_instance_anomalous_users'),
    ('dim_ping_instance', 'dim_ping_instance')
    ])
}},

user_counts AS (

  SELECT
    ping_created_date_month  AS reporting_month,
    ping_delivery_type       AS delivery_type,
    ping_deployment_type     AS deployment_type,
    SUM(instance_user_count) AS total_user_count
  FROM mart_ping_instance
  WHERE ping_created_date_month BETWEEN '2022-01-01' AND DATE_TRUNC('month', CURRENT_DATE) - 1 --arbitrary date range, exclude current month
    AND is_last_ping_of_month = TRUE
    AND (ping_deployment_type = 'GitLab.com'
      OR is_internal = FALSE) --exclude internal installations
  GROUP BY 1, 2, 3

),

paid_seats AS (

  SELECT
    arr_month,
    product_delivery_type,
    product_deployment_type,
    SUM(quantity) AS seat_count
  FROM mart_arr
  WHERE arr_month BETWEEN '2022-01-01' AND DATE_TRUNC('month', CURRENT_DATE) - 1 --arbitrary date range, exclude current month
    AND (product_category = 'Base Products' --do not pull in add-ons, could cause double-counting of users
      OR product_rate_plan_name ILIKE '%enterprise agile planning%') --these seats are incremental on top of base product seats
    AND subscription_status IN ('Active', 'Cancelled')
  GROUP BY 1, 2, 3

),

anomalous_user_counts AS (

  SELECT
    fct_ping_instance_anomalous_users.ping_created_date_month AS reporting_month,
    dim_ping_instance.ping_delivery_type                      AS delivery_type,
    dim_ping_instance.ping_deployment_type                    AS deployment_type,
    -- Count users in instances flagged for anomalous growth
    SUM(CASE 
      WHEN fct_ping_instance_anomalous_users.is_anomalous_user_count_growth_zscore = TRUE 
      THEN fct_ping_instance_anomalous_users.corrected_user_count 
      ELSE 0 
    END) AS total_anomalous_users,
    -- Count users in instances flagged as likely duplicates
    SUM(CASE 
      WHEN fct_ping_instance_anomalous_users.is_likely_duplicate_same_large_user_count = TRUE 
      THEN fct_ping_instance_anomalous_users.corrected_user_count 
      ELSE 0 
    END) AS total_duplicate_users,
    -- Count users in instances flagged as anomalous OR duplicate (avoiding double counting)
    SUM(CASE 
      WHEN fct_ping_instance_anomalous_users.is_anomalous_or_duplicate = TRUE 
      THEN fct_ping_instance_anomalous_users.corrected_user_count 
      ELSE 0 
    END) AS total_anomalous_or_duplicate_users
  FROM fct_ping_instance_anomalous_users
  INNER JOIN dim_ping_instance
    ON fct_ping_instance_anomalous_users.dim_ping_instance_id = dim_ping_instance.dim_ping_instance_id
  WHERE fct_ping_instance_anomalous_users.ping_created_date_month BETWEEN '2022-01-01' AND DATE_TRUNC('month', CURRENT_DATE) - 1
  GROUP BY 1, 2, 3

),

counts_combined AS (

  SELECT
    user_counts.reporting_month,
    dim_date.is_first_day_of_last_month_of_fiscal_quarter,
    dim_date.fiscal_quarter_name_fy,
    user_counts.delivery_type,
    user_counts.deployment_type,
    user_counts.total_user_count,
    CASE
      WHEN paid_seats.seat_count > user_counts.total_user_count THEN user_counts.total_user_count --handle cases where more seats are sold than there are reported registered users (ex: Dedicated)
      ELSE IFNULL(paid_seats.seat_count, 0) --using seat count to define paid
    END                                                                   AS paid_user_count,
    total_user_count - paid_user_count                                    AS free_user_count,
    -- NEW: Add anomalous and duplicate user counts (three separate fields for flexibility)
    COALESCE(anomalous_user_counts.total_anomalous_users, 0)              AS total_anomalous_users,
    COALESCE(anomalous_user_counts.total_duplicate_users, 0)              AS total_duplicate_users,
    COALESCE(anomalous_user_counts.total_anomalous_or_duplicate_users, 0) AS total_anomalous_or_duplicate_users
  FROM user_counts
  LEFT JOIN paid_seats --LEFT join because the first several months of reported Dedicated users did not have any paid seats
    ON user_counts.reporting_month = paid_seats.arr_month
      AND user_counts.delivery_type = paid_seats.product_delivery_type
      AND user_counts.deployment_type = paid_seats.product_deployment_type
  LEFT JOIN anomalous_user_counts
    ON user_counts.reporting_month = anomalous_user_counts.reporting_month
      AND user_counts.delivery_type = anomalous_user_counts.delivery_type
      AND user_counts.deployment_type = anomalous_user_counts.deployment_type
  INNER JOIN dim_date
    ON user_counts.reporting_month = dim_date.date_actual

)

SELECT *
FROM counts_combined