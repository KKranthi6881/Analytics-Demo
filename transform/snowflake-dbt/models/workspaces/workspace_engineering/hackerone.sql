WITH source AS (

  SELECT *
  FROM {{ ref('hackerone_source') }}

),

base AS (

  SELECT
    id,
    state,
    created_at,
    bounties_array,
    bounties_array[0].attributes.amount::NUMBER                                                                   AS amount,
    REPLACE(bounties_array[0].relationships.report.data.attributes.issue_tracker_reference_url::VARIANT, '"', '') AS issue_url,
    uploaded_at
  FROM source

)

SELECT *
FROM base
