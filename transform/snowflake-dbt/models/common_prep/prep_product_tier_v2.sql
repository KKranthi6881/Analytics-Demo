{{ config(
    tags=["mnpi_exception"]
) }}

WITH product_tier_mapping AS (
  -- Source distinct tier combinations from prep_product_detail v2
  SELECT DISTINCT
    product_tier_historical,
    product_tier_name AS product_tier,
    product_delivery_type,
    product_deployment_type,
    product_ranking
  FROM {{ ref('prep_product_detail', v=2) }} AS prep_product_detail
  WHERE product_tier_historical NOT LIKE '%Not Applicable%'

  UNION ALL

  -- Logic for handling Not Applicable Tier IDs
  SELECT DISTINCT
    product_tier_historical,
    product_tier_name                               AS product_tier,
    LISTAGG(DISTINCT product_delivery_type, ', ')   AS product_delivery_type_na,
    LISTAGG(DISTINCT product_deployment_type, ', ') AS product_deployment_type_na,
    product_ranking
  FROM {{ ref('prep_product_detail', v=2) }} AS prep_product_detail
  WHERE product_tier_historical LIKE '%Not Applicable%'
  GROUP BY product_tier_historical, product_tier_name, product_ranking
),

mapping AS (
  SELECT DISTINCT
    product_tier_historical,
    product_tier,
    product_delivery_type,
    product_deployment_type,
    product_ranking
  FROM product_tier_mapping

  UNION ALL

  SELECT
    'SaaS - Free' AS product_tier_historical,
    'SaaS - Free' AS product_tier,
    'SaaS'        AS product_delivery_type,
    'GitLab.com'  AS product_deployment_type,
    0             AS product_ranking

  UNION ALL

  SELECT
    'Self-Managed - Free' AS product_tier_historical,
    'Self-Managed - Free' AS product_tier,
    'Self-Managed'        AS product_delivery_type,
    'Self-Managed'        AS product_deployment_type,
    0                     AS product_ranking

  UNION ALL

  SELECT
    'SaaS - Trial: Gold'     AS product_tier_historical,
    'SaaS - Trial: Ultimate' AS product_tier,
    'SaaS'                   AS product_delivery_type,
    'GitLab.com'             AS product_deployment_type,
    0                        AS product_ranking

  UNION ALL

  SELECT
    'Self-Managed - Trial: Ultimate' AS product_tier_historical,
    'Self-Managed - Trial: Ultimate' AS product_tier,
    'Self-Managed'                   AS product_delivery_type,
    'Self-Managed'                   AS product_deployment_type,
    0                                AS product_ranking
),

final AS (
  SELECT
    MD5(CAST(COALESCE(CAST(product_tier_historical AS TEXT), '_dbt_utils_surrogate_key_null_') AS TEXT)) AS dim_product_tier_id,
    product_tier_historical,
    SPLIT_PART(product_tier_historical, ' - ', -1)                                                       AS product_tier_historical_short,
    product_tier                                                                                         AS product_tier_name,
    SPLIT_PART(product_tier, ' - ', -1)                                                                  AS product_tier_name_short,
    product_delivery_type,
    product_deployment_type,
    product_ranking
  FROM mapping

  UNION ALL

  SELECT
    MD5('-1')                        AS dim_product_tier_id,
    '(Unknown Historical Tier)'      AS product_tier_historical,
    '(Unknown Historical Tier Name)' AS product_tier_historical_short,
    '(Unknown Tier)'                 AS product_tier_name,
    '(Unknown Tier Name)'            AS product_tier_name_short,
    '(Unknown Delivery Type)'        AS product_delivery_type,
    '(Unknown Deployment Type)'      AS product_deployment_type,
    -1                               AS product_ranking
)

{{ dbt_audit(
    cte_ref="final",
    created_by="@snalamaru",
    updated_by="@apiaseczna",
    created_date="2020-12-29",
    updated_date="2025-10-15"
) }}
