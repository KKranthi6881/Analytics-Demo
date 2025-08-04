WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_business_account_source') }}
)

SELECT * FROM source