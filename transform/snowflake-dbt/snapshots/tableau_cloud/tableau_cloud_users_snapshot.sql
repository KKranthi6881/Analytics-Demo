{% snapshot tableau_cloud_users_weekly_snapshot %}

{{
    config(
      unique_key='tableau_cloud_users_snapshot_id',
      strategy='timestamp',
      updated_at='uploaded_at',
      invalidate_hard_deletes=True,
      post_hook=["{{ rolling_window_delete('uploaded_at','month',24) }}"]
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
