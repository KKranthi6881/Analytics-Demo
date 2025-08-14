{{ config(
    materialized="table"
    )
}}
WITH source AS (
  SELECT
    (REPLACE(availability_percentage, '%', '') / 100)::NUMBER(5, 4) AS availability_percentage, -- update varchar to number
    availability_date::DATE                                         AS availability_date,
    tenant::VARCHAR                                                 AS tenant,
    datetime_recorded::TIMESTAMP                                    AS datetime_recorded_s3,
    uploaded_at::TIMESTAMP                                          AS uploaded_at
  FROM {{ source('gitlab_availability', 'gitlab_com') }}
),

dedupped AS (
  SELECT *
  FROM source
  QUALIFY ROW_NUMBER() OVER (PARTITION BY availability_date, tenant ORDER BY uploaded_at DESC) = 1
)

SELECT *
FROM dedupped
