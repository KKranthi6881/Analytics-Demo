{% snapshot sfdc_account_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
          invalidate_hard_deletes=True,
          tags=["six_hourly"],
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'account') }}
    
{% endsnapshot %}
