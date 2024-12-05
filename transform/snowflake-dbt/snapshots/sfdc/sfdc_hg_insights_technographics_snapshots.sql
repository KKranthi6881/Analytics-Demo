{% snapshot sfdc_hg_insights_technographics_snapshots %}
            
    {{
        config(
          unique_key='hg_unique_record_id',
          strategy='timestamp',
          updated_at='system_mod_stamp',
        )
    }}
    
    SELECT * 
    FROM {{ ref('sfdc_hg_insights_technographics_source') }}
    --FROM {{ source('salesforce', 'sfdc_hg_insights_technographics_source') }}
    
{% endsnapshot %}