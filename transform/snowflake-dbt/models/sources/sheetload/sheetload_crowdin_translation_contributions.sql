
WITH source AS (
  SELECT *
  FROM {{ source('sheetload', 'crowdin_translation_contributions') }}
), renamed AS (
  SELECT 
    Username::VARCHAR       AS Username,
    Language_ID::VARCHAR       AS Language_ID,
    Month::VARCHAR       AS Month,
    Unit::VARCHAR       AS Unit,
    Translated::integer       AS Translated,
    Target_units::integer       AS Target_units,
    Approved::integer       AS Approved,
    Voted::integer       AS Voted,
    Positive_Votes::integer       AS Positive_Votes,
    Negative_Votes::integer       AS Negative_Votes,
    Received_Approvals::integer       AS Received_Approvals
  FROM source
)
SELECT *
FROM renamed

