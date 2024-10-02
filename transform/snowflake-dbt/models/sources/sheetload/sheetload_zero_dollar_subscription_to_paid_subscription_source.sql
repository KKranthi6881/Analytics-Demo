WITH source AS (

  SELECT 
    dim_original_subscription_id_zero_duo_trial,
    dim_original_subscription_id_paid_plan
  FROM {{ source('sheetload','zero_dollar_trial_sub_mapping') }}

)
SELECT * 
FROM source