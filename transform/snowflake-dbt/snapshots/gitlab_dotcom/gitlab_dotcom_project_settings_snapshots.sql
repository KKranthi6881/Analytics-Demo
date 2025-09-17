{% snapshot gitlab_dotcom_project_settings_snapshots %}

    {{
        config(
          unique_key='project_id',
          strategy='timestamp',
          updated_at='updated_at',
          invalidate_hard_deletes=True
        )
    }}

    SELECT *
    FROM {{ source('gitlab_dotcom', 'project_settings') }}
    QUALIFY (ROW_NUMBER() OVER (PARTITION BY project_id ORDER BY updated_at DESC) = 1)

{% endsnapshot %}