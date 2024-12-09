{% snapshot sfdc_user_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'user') }}
    
{% endsnapshot %}
