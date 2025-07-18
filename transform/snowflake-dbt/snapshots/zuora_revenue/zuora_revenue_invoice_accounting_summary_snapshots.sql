{% snapshot zuora_revenue_invoice_accounting_summary_snapshots %}

    {{
        config(
          strategy='timestamp',
          unique_key='revenue_snapshot_id',
          updated_at='validuntil',
        )
    }}
    
    SELECT
        revenueperiodid || '-' || revenuecontractlineid || '-' || rootrevenuecontractlineid || '-' || revenuecontractid || '-' || accountingtypeid || '-' || accountingsegment || '-' || scheduletype AS revenue_snapshot_id,
        *
    FROM {{ source('zuora_revenue_share','zuora_revenue_invoice_accounting_summary') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY revenue_snapshot_id ORDER BY validuntil DESC) = 1

{% endsnapshot %}