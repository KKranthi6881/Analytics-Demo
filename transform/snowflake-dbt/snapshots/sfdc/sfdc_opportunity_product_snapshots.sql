{% snapshot sfdc_opportunity_product_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'opportunity_product') }}
    
{% endsnapshot %}