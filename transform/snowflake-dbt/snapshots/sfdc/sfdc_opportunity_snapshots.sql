{% snapshot sfdc_opportunity_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
          invalidate_hard_deletes=True,
          tags=["six_hourly"],
        )
    }}
    
    SELECT * EXCLUDE (_sdc_batched_at, _sdc_extracted_at, _sdc_received_at, _sdc_sequence, _sdc_table_version)
    FROM {{ source('salesforce', 'opportunity') }}
    
{% endsnapshot %}
