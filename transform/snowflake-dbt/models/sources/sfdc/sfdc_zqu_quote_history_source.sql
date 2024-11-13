{{ config(
    tags=["mnpi"]
) }}

WITH source AS (

    SELECT *
    FROM {{ source('salesforce', 'zqu_quote_history') }}

), renamed AS (

  SELECT
    createdbyid::VARCHAR                                   AS created_by_id,
    createddate::TIMESTAMP                                 AS created_date,
    datatype::VARCHAR                                      AS data_type,
    field::VARCHAR                                         AS changed_field,
    id::VARCHAR                                            AS quote_change_id,
    parentid::VARCHAR                                      AS zqu_quote_id,
    oldvalue__bo::BOOLEAN                                  AS oldvalue_bo,
    oldvalue__de::DECIMAL                                  AS oldvalue_de,
    oldvalue__fl::FLOAT                                    AS oldvalue_fl,
    oldvalue__st::VARCHAR                                  AS oldvalue_st,
    newvalue__bo::BOOLEAN                                  AS newvalue_bo,
    newvalue__de::DECIMAL                                  AS newvalue_de,
    newvalue__fl::FLOAT                                    AS newvalue_fl,
    newvalue__st::VARCHAR                                  AS newvalue_st,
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
