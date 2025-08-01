{% snapshot zuora_revenue_share_accounting_type_snapshots %}

    {{
        config(
          strategy='timestamp',
          unique_key='revenueaccounttypeid',
          updated_at='incrementalrefreshdate',
        )
    }}
    
    SELECT * 
    FROM {{ source('zuora_revenue_share', 'zuora_revenue_share_accounting_type') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY revenueaccounttypeid ORDER BY incrementalrefreshdate DESC) = 1

{% endsnapshot %}
