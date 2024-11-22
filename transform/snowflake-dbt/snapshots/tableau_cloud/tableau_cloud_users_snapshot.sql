{% snapshot tableau_cloud_users_weekly_snapshot %}

{{
    config(
      target_schema='your_target_schema',
      unique_key='snapshot_key',
      strategy='timestamp',
      updated_at='snapshot_date'
    )
}}

WITH source AS (
  SELECT *
  FROM {{ source('tableau_cloud','users') }}
),

snapshot_data AS (
  SELECT
    {{ dbt_utils.surrogate_key(['current_date()', 'user_id', 'user_license_type']) }} AS snapshot_key,
    current_date() AS snapshot_date,
    *
  FROM source
)

SELECT *
FROM snapshot_data

{% endsnapshot %}