 WITH source AS(
 SELECT *
  FROM {{ source('coupa', 'order_line') }}
  WHERE NOT _fivetran_deleted --means it was deleted in source system and fivetran can't see it anymore


),

renamed AS (

  SELECT
    id::INT                                                          AS line_id,
    line_num::INT                                                    AS line_num,
    order_header_id::INT                                             AS order_header_id,
    order_header_number::INT                                         AS order_header_number,
    LISTAGG(line.line_description, '| ') WITHIN GROUP (ORDER BY line.line_num)::VARCHAR      AS line_descriptions,
    NULLIF(line.custom_fields['amort-start-date'], '')::DATE         AS line_start_date,
    NULLIF(line.custom_fields['amort-end-date'], '')::DATE           AS line_end_date,
    commodity_id::VARCHAR                                            AS commodity_id,
    account_id::VARCHAR                                              AS account_id,
    account_total_currency_id::INT                                   AS account_total_currency_id,
    reporting_total::FLOAT                                           AS line_usd_price 
  FROM source

)

SELECT *
FROM renamed
