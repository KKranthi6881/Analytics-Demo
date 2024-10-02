WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'zero_dollar_trial_sub_mapping') }}

)

SELECT *
FROM source