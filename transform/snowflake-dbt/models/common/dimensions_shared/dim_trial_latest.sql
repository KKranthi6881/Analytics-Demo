{{ config(
    tags=["product", "mnpi_exception"],
    snowflake_warehouse=generate_warehouse_name('XL')
) }}


WITH latest_trial_per_namespace AS (

    SELECT
      --Primary Key
      trial_pk,

      --Foreign Keys
      prep_trial.internal_order_id                                                    AS order_id,
      prep_trial.dim_namespace_id                                                     AS dim_namespace_id,
      prep_trial.internal_customer_id                                                 AS customer_id,
      prep_trial.product_rate_plan_id                                                 AS dim_product_rate_plan_id,

      --Source Tracking
      prep_trial.order_source                                                         AS order_source,

      --Other Attributes
      prep_trial.trial_start_date                                                     AS order_start_date,
      prep_trial.trial_end_date                                                       AS order_end_date,
      prep_trial.order_created_at,
      prep_trial.order_updated_at

    FROM {{ ref('prep_trial')}}
    WHERE valid_to IS NULL
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY dim_namespace_id 
      ORDER BY trial_start_date DESC, internal_order_id DESC
    ) = 1

)

{{ dbt_audit(
    cte_ref="latest_trial_per_namespace",
    created_by="@snalamaru",
    updated_by="@utkarsh060",
    created_date="2023-06-26",
    updated_date="2025-08-21"
) }}
