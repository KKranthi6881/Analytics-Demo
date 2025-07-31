{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','campaign') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::VARCHAR                               AS campaign_id,
    account_id::VARCHAR                       AS campaign_account_id,
    configured_status::VARCHAR                AS campaign_configured_status,
    effective_status::VARCHAR                 AS campaign_effective_status,
    funding_instrument_id::VARCHAR            AS campaign_funding_instrument_id,
    is_processing::BOOLEAN                    AS is_campaign_processing,
    name::VARCHAR                             AS campaign_name,
    objective::VARCHAR                        AS campaign_objective,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed