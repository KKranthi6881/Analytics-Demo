{% snapshot zuora_revenue_share_calendar_snapshots %}

    {{
        config(
          strategy='timestamp',
          unique_key='accountingperiodid',
          updated_at='incrementalrefreshdate',
        )
    }}
    
    SELECT * 
    FROM {{ source('zuora_revenue_share', 'zuora_revenue_share_calendar') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY accountingperiodid ORDER BY incrementalrefreshdate DESC) = 1

{% endsnapshot %}
