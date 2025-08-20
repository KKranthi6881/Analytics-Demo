{{
    config(
        materialized='incremental'
    )
}}

WITH dates AS (
  
		SELECT *
		FROM {{ ref('dim_date') }}
  
), usage_ping_metrics AS (
  
		SELECT *
		FROM {{ ref('dim_ping_metric') }}

), saas_usage_ping AS (
  
		SELECT prep_saas_usage_ping_namespace.*
		FROM {{ ref('prep_saas_usage_ping_namespace') }} AS prep_saas_usage_ping_namespace
		LEFT JOIN usage_ping_metrics
  			ON prep_saas_usage_ping_namespace.ping_name = usage_ping_metrics.metrics_path
		WHERE prep_saas_usage_ping_namespace.ping_date >= '2021-03-01'::DATE
			AND DATE_TRUNC('month', prep_saas_usage_ping_namespace.ping_date) = '2025-08-01'::DATE -- TODO: For testing, remove before merging MR
			AND (ARRAY_SIZE(usage_ping_metrics.performance_indicator_type) > 0
				OR prep_saas_usage_ping_namespace.ping_name like '%usage_activity_by_stage%')
			AND prep_saas_usage_ping_namespace.counter_value > 0 -- Filter out non-instances
			AND prep_saas_usage_ping_namespace.ping_date <= CURRENT_DATE -- Return data for complete month and current month
			{% if is_incremental() %}
			AND prep_saas_usage_ping_namespace.ping_date > (SELECT MAX(prep_saas_usage_ping_namespace.ping_date) FROM {{ this }})
			{% endif %}

), saas_last_monthly_ping_per_account AS (
  
		SELECT
			saas_usage_ping.dim_namespace_id,
			dates.first_day_of_month 					AS snapshot_month,
			saas_usage_ping.ping_date,
			saas_usage_ping.ping_name 				AS metrics_path,
			saas_usage_ping.counter_value     AS metrics_value
		FROM saas_usage_ping
		INNER JOIN dates
			ON saas_usage_ping.ping_date = dates.date_day
		QUALIFY ROW_NUMBER() OVER (
		PARTITION BY
			saas_usage_ping.dim_namespace_id,
			dates.first_day_of_month,
			saas_usage_ping.ping_name
		ORDER BY
			saas_usage_ping.ping_date DESC
		) = 1
  
), flattened_metrics AS (
  
		SELECT
			dim_namespace_id,
			snapshot_month,
			ping_date,
			metrics_path,
			metrics_value
		FROM saas_last_monthly_ping_per_account
  
)

SELECT *
FROM flattened_metrics
