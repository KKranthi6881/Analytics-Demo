{{ config(
    tags=["mnpi"]
) }}

WITH source AS (

    SELECT *
    FROM {{ source('salesforce', 'zqu_quote_history') }}

), renamed AS (

  SELECT
    createdbyid::VARCHAR                                    AS created_by_id,
    createddate::TIMESTAMP                                  AS created_date,
    datatype::VARCHAR                                       AS data_type,
    field::VARCHAR                                          AS changed_field,
    id::VARCHAR                                             AS quote_change_id,
    parentid::VARCHAR                                       AS zqu_quote_id,
    COALESCE(
      oldvalue__bo::BOOLEAN,
      oldvalue__de::DECIMAL,
      oldvalue__fl::FLOAT,
      oldvalue__st::VARCHAR
    )                                                      AS old_value,
    COALESCE(
      newvalue__bo::BOOLEAN,
      newvalue__de::DECIMAL,
      newvalue__fl::FLOAT,
      newvalue__st::VARCHAR
    )                                                      AS new_value,
    isdeleted::BOOLEAN                                     AS is_deleted,
    _sdc_extracted_at::TIMESTAMP_TZ                        AS sdc_extracted_at,
    _sdc_received_at::TIMESTAMP_TZ                         AS sdc_received_at,
    _sdc_batched_at::TIMESTAMP_TZ                          AS sdc_batched_at,
    _sdc_sequence::NUMBER                                  AS sdc_sequence,
    _sdc_table_version::NUMBER                             AS sdc_table_version
  FROM source
)

SELECT *
FROM renamed
