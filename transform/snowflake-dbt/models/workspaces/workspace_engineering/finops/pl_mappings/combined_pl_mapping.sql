WITH cte_append AS (

  SELECT *
  FROM {{ ref('prep_gcp_billing_attribute_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_repo_storage_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_container_registry_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_ci_build_artifact_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_ci_runner_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_haproxy_ratio_daily') }}
  UNION ALL
  SELECT *
  FROM {{ ref('prep_pubsub_ratio_daily') }}
)

SELECT
  date_day,
  gcp_project_id,
  gcp_service_description,
  gcp_sku_description,
  infra_label,
  env_label,
  runner_label,
  full_path,
  LOWER(pl_category)           AS pl_category,
  pl_percent,
  LISTAGG(DISTINCT from_mapping, ' || ') WITHIN GROUP (
    ORDER BY from_mapping ASC) AS from_mapping
FROM cte_append
{{ dbt_utils.group_by(n=10) }}