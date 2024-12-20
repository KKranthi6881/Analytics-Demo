{% snapshot sfdc_opportunity_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='systemmodstamp',
          invalidate_hard_deletes=True,
        )
    }}
    
    SELECT *
    FROM {{ source('salesforce', 'opportunity') }}
    
{% endsnapshot %}
