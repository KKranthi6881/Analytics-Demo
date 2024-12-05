{% snapshot sfdc_opportunity_product_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='system_mod_stamp',
        )
    }}
    
    SELECT * 
    FROM {{ ref('sfdc_opportunity_product_source') }}
    
{% endsnapshot %}