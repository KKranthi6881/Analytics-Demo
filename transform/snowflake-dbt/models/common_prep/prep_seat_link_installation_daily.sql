{{ config(
    materialized='table',
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_product_detail', 'prep_product_detail'),
    ('seat_link_source', 'customers_db_license_seat_links_source'),
    ('prep_order', 'prep_order'),
    ('prep_host', 'prep_host'), 
    ('prep_subscription', 'prep_subscription'),

])}},

product_details AS (

    SELECT DISTINCT
      prep_product_detail.product_rate_plan_id,
      prep_product_detail.dim_product_tier_id,
      prep_product_detail.product_delivery_type,
      prep_product_detail.product_deployment_type
    FROM prep_product_detail
    WHERE prep_product_detail.product_deployment_type IN ('Self-Managed', 'Dedicated')


), seat_link AS (

    SELECT
      {{ dbt_utils.generate_surrogate_key(['prep_host.dim_host_id', 'seat_link_source.uuid'])}}      AS dim_installation_id,
      seat_link_source.zuora_subscription_id                                                         AS dim_subscription_id,
      prep_subscription.dim_subscription_id_original                                       AS dim_subscription_id_original,
      seat_link_source.zuora_subscription_name                                                       AS subscription_name,
      seat_link_source.hostname                                                                      AS host_name,
      prep_host.dim_host_id,
      seat_link_source.uuid                                                                          AS dim_instance_id,
      {{ get_keyed_nulls('product_details.dim_product_tier_id') }}                         AS dim_product_tier_id,
      product_details.product_delivery_type,
      product_details.product_deployment_type,
      seat_link_source.report_date,
      seat_link_source.created_at,
      seat_link_source.updated_at,
      seat_link_source.active_user_count,
      seat_link_source.license_user_count,
      seat_link_source.max_historical_user_count,
      seat_link_source.add_on_metrics_user_count
    FROM seat_link_source
    INNER JOIN prep_order
      ON seat_link_source.order_id = prep_order.internal_order_id
    LEFT JOIN prep_host
      ON seat_link_source.hostname = prep_host.host_name
    LEFT OUTER JOIN product_details
      ON prep_order.product_rate_plan_id = product_details.product_rate_plan_id
    LEFT JOIN prep_subscription
      ON seat_link_source.zuora_subscription_id = prep_subscription.dim_subscription_id
    WHERE prep_host.dim_host_id IS NOT NULL AND seat_link_source.uuid IS NOT NULL

), base_tier_records AS (

  SELECT
    dim_installation_id,
    dim_subscription_id,
    dim_subscription_id_original,
    subscription_name,
    host_name,
    dim_host_id,
    dim_instance_id,
    dim_product_tier_id,
    product_delivery_type,
    product_deployment_type,
    report_date,
    created_at,
    updated_at,
    'GitLab_base'                 AS add_on_type_original,
    'GitLab'                      AS assignable_feature_set,
    active_user_count,
    license_user_count,
    max_historical_user_count
  FROM seat_link

), add_on_records AS (

  SELECT
    seat_link.dim_installation_id,
    seat_link.dim_subscription_id,
    seat_link.dim_subscription_id_original,
    seat_link.subscription_name,
    seat_link.host_name,
    seat_link.dim_host_id,
    seat_link.dim_instance_id,
    seat_link.dim_product_tier_id,
    seat_link.product_delivery_type,
    seat_link.product_deployment_type,
    seat_link.report_date,
    seat_link.created_at,
    seat_link.updated_at,
    TRIM(unnest.value['add_on_type'], '"') AS add_on_type_original,
    CASE
      WHEN add_on_type_original = 'code_suggestions'
        THEN 'Duo Pro'
      WHEN add_on_type_original = 'duo_enterprise'
        THEN 'Duo Enterprise'
      WHEN add_on_type_original = 'duo_amazon_q'
        THEN 'Duo with Amazon Q'
      WHEN add_on_type_original IN ('duo_core', 'duo_nano')
        THEN 'Duo Core'
      ELSE add_on_type_original
    END                                                                 AS assignable_feature_set,
    /* Since there is no seat assignment for Gitlab Duo with Amazon Q at launch and the product is sold 1:1 with base tier seats,
      we assume the Duo with Amazon Q billable seats are equal to the base tier billable seats. */
    IFF(add_on_type_original = 'duo_amazon_q', 
        seat_link.active_user_count,  -- Use base tier billable users
        unnest.value['assigned_seats'])  -- Use add-on assigned seats for other products
                                                                        AS active_user_count,
    unnest.value['purchased_seats']                                     AS license_user_count,
    NULL                                                                AS max_historical_user_count
  FROM seat_link
  LEFT JOIN LATERAL FLATTEN(INPUT => PARSE_JSON(seat_link.add_on_metrics_user_count), OUTER => FALSE) AS unnest

), unioned_seat_link AS (

  SELECT * FROM base_tier_records
  UNION ALL
  SELECT * FROM add_on_records

),

final AS (

  SELECT
    {{ dbt_utils.generate_surrogate_key(['report_date', 'dim_installation_id', 'assignable_feature_set'])}} AS daily_seat_link_installation_product_sk,
    report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_host_id,
    dim_instance_id,
    dim_installation_id,
    dim_product_tier_id,

    host_name,
    subscription_name,
    product_delivery_type,
    product_deployment_type,
    add_on_type_original,
    assignable_feature_set,
    license_user_count,
    active_user_count,
    max_historical_user_count,
    created_at,
    updated_at
  FROM unioned_seat_link
  QUALIFY ROW_NUMBER() OVER (PARTITION BY report_date, dim_installation_id, assignable_feature_set ORDER BY updated_at DESC, active_user_count DESC) = 1

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@utkarsh060",
    updated_by="@utkarsh060",
    created_date="2024-10-30",
    updated_date="2025-09-17"
) }}
