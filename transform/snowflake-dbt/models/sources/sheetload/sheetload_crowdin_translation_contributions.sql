WITH source AS (
  SELECT *
  FROM {{ source('sheetload', 'sheetload_crowdin_translation_contributions') }}
  
), renamed AS (

  SELECT 
    USERNAME::VARCHAR       AS username,
    LANGUAGE_ID::VARCHAR    AS language_id,
    MONTH::VARCHAR          AS month,
    UNIT::VARCHAR           AS unit,
    TRANSLATED::INTEGER     AS translated,
    TARGET_UNITS::INTEGER   AS target_units,
    APPROVED::INTEGER       AS approved,
    VOTED::INTEGER          AS voted,
    POSITIVE_VOTES::INTEGER AS positive_votes,
    NEGATIVE_VOTES::INTEGER AS negative_votes,
    RECEIVED_APPROVALS::INTEGER AS received_approvals
  FROM source
)
SELECT *
FROM renamed

