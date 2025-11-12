WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_zuora_overage_submissions') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT
      id::NUMBER                       AS zuora_overage_submission_id,
      submitted_at::TIMESTAMP          AS submitted_at,
      completed_at::TIMESTAMP          AS completed_at,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at,
      record_count::NUMBER             AS record_count,
      file_size::NUMBER                AS file_size,
      billing_month::VARCHAR           AS billing_month,
      status::NUMBER                   AS zuora_submission_status,
      retry_count::NUMBER              AS retry_count,
      check_import_status_url::VARCHAR AS check_import_status_url,
      import_status::VARCHAR           AS import_status,
      error_message::VARCHAR           AS error_message,
      zuora_response::VARIANT          AS zuora_response
    FROM source

)

SELECT *
FROM renamed
