
WITH source AS (
  SELECT *
  FROM {{ source('sheetload', 'crowdin_translation_contributions') }}
), renamed AS (
  SELECT 
    Username::VARCHAR       AS Username,
    Language_ID::VARCHAR       AS Language_ID,
    Month::VARCHAR       AS Month,
    Unit::VARCHAR       AS Unit,
    Translated::INTEGER       AS Translated,
    Target_units::INTEGER       AS Target_units,
    Approved::INTEGER       AS Approved,
    Voted::INTEGER       AS Voted,
    Positive_Votes::INTEGER       AS Positive_Votes,
    Negative_Votes::INTEGER       AS Negative_Votes,
    Received_Approvals::INTEGER       AS Received_Approvals
  FROM source
)
SELECT *
FROM renamed

