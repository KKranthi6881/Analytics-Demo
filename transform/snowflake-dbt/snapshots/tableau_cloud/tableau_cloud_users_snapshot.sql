{% snapshot tableau_cloud_users_weekly_snapshot %}

{{
    config(
      target_schema='prod.restricted_safe_common',
      unique_key='tableau_cloud_users_snapshot_id',
      strategy='timestamp',
      updated_at='snapshot_date',
      invalidate_hard_deletes=True,
      tags=["tableau_cloud", "weekly"]
    )
}}

WITH snapshot_data AS (
  SELECT
    {{ dbt_utils.surrogate_key(['current_date()', 'user_id', 'user_license_type']) }} AS tableau_cloud_users_snapshot_id,
    current_date() AS snapshot_date,
    *
  FROM {{ source('tableau_cloud', 'users') }}
)

SELECT *
FROM snapshot_data

{% endsnapshot %}
