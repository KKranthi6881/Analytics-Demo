WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_zuora_overage_submissions') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS zuora_overage_submission_id,
      zuora_overage_record_id::NUMBER  AS zuora_overage_record_id,
      submission_status::VARCHAR       AS submission_status,
      submitted_at::TIMESTAMP          AS submitted_at,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
