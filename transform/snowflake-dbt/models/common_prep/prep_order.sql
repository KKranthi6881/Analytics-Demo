WITH source AS (

  SELECT *
  FROM {{ ref('prep_order_union') }}

),

final AS (

  SELECT
    --Surrogate Key
    {{ dbt_utils.generate_surrogate_key(['order_id']) }} AS dim_order_sk,

    --Natural Key
    order_id                                                                              AS internal_order_id, --Can only be joined to CDot Orders

    --Foreign Keys
    customer_id                                                                           AS user_id,
    billing_account_id                                                                    AS dim_billing_account_id,
    zuora_account_id,
    product_rate_plan_id,
    subscription_id                                                                       AS dim_subscription_id,
    subscription_name,
    subscription_name_slugify,
    gitlab_namespace_id                                                                   AS dim_namespace_id,

    --Other attributes
    gitlab_namespace_name                                                                 AS namespace_name,
    order_start_date,
    order_end_date,
    order_quantity,
    order_created_at,
    order_updated_at,
    amendment_type,
    order_is_trial                                                                        AS is_order_trial,
    last_extra_ci_minutes_sync_at,
    increased_billing_rate_notified_at,
    order_source,
    task_instance,
    data_source,
    trial_id -- Links to trials data 

  FROM source

)

SELECT *
FROM final
