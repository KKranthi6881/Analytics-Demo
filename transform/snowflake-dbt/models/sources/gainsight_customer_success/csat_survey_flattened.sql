WITH source AS (
  SELECT *
  FROM {{ source('gainsight_customer_success','sf_1_i_0025_dxe_6_kkg_8_jcv_1_ibzm_5_harjdqsio_1_m_2_k') }}
),

csat_sheetload AS (
  SELECT *
  FROM {{ source('sheetload','csat_open_text_themes_upload') }}
),

renamed AS (

  SELECT
    source.gsid::VARCHAR                           AS gsid,
    source._fivetran_deleted::BOOLEAN              AS _fivetran_deleted,
    source._fivetran_synced::TIMESTAMP             AS _fivetran_synced,
    source.sq_000574_value::VARCHAR                AS sq_000574_value,
    source.saa_0002363_sq_000579_value::NUMBER     AS saa_0002363_sq_000579_value,
    source.sq_000576_score::NUMBER                 AS sq_000576_score,
    source.survey_id::VARCHAR                      AS survey_id,
    source.created_at::TIMESTAMP_TZ                AS created_at,
    source.modified_by::VARCHAR                    AS modified_by,
    source.participant_id::VARCHAR                 AS participant_id,
    source.saa_0002361_sq_000579_value::NUMBER     AS saa_0002361_sq_000579_value,
    source.modified_at::TIMESTAMP_TZ               AS modified_at,
    source.sq_000577_value::VARCHAR                AS sq_000577_value,
    source.saa_0002364_sq_000579_value::NUMBER     AS saa_0002364_sq_000579_value,
    source.sq_000577_score::NUMBER                 AS sq_000577_score,
    source.sq_000574_score::NUMBER                 AS sq_000574_score,
    source.deleted::BOOLEAN                        AS is_deleted,
    source.responded_date::TIMESTAMP_TZ            AS responded_date,
    source.sq_000575_score::NUMBER                 AS sq_000575_score,
    source.created_by::VARCHAR                     AS created_by,
    source.company_id::VARCHAR                     AS company_id,
    source.saa_0002401_sq_000579_value::NUMBER     AS saa_0002401_sq_000579_value,
    source.saa_0002362_sq_000579_value::NUMBER     AS saa_0002362_sq_000579_value,
    source.sq_000575_value::VARCHAR                AS sq_000575_value,
    source.sq_000578::VARCHAR                      AS sq_000578,
    source.person_id::VARCHAR                      AS person_id,
    source.sq_000576_value::VARCHAR                AS sq_000576_value,
    source.saa_0002360_sq_000579_value::NUMBER     AS saa_0002360_sq_000579_value,
    source.sq_000579_answers::VARCHAR              AS sq_000579_answers,
    sourcecomment_themes::VARCHAR                  AS csat_open_text_themes
  FROM source
  left join csat_sheetload 
    ON csat_sheetload.gsid = source.gsid
)

SELECT *
FROM renamed
