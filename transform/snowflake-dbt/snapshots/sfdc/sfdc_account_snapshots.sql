{% snapshot sfdc_account_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='systemmodstamp',
          tags=["six_hourly"],
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'account') }}
    
{% endsnapshot %}
