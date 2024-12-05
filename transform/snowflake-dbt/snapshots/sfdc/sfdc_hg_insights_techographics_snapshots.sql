{% snapshot sfdc_hg_insights_techographic_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='systemmodstamp',
        )
    }}
    
    SELECT * 
    FROM {{ source('salesforce', 'HG_Insights__HGTechnographic__c') }}
    
{% endsnapshot %}