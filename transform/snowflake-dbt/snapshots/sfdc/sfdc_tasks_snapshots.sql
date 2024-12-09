{% snapshot sfdc_tasks_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'task') }}
    
{% endsnapshot %}
