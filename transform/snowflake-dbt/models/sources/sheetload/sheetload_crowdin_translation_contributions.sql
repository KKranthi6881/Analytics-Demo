WITH source AS (
  SELECT *
  FROM {{ source('sheetload', 'crowdin_translation_contributions') }}
  
), renamed AS (

  SELECT 
    user_name::VARCHAR          AS user_name,
    language_id::VARCHAR        AS language_id,
    month::VARCHAR              AS month,
    unit::VARCHAR               AS unit,
    translated::INTEGER         AS translated,
    target_units::INTEGER       AS target_units,
    approved::INTEGER           AS approved,
    voted::INTEGER              AS voted,
    positive_votes::INTEGER     AS positive_votes,
    negative_votes::INTEGER     AS negative_votes,
    received_approvals::INTEGER AS received_approvals
  FROM source
)
SELECT *
FROM renamed

