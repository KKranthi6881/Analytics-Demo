{% snapshot zuora_revenue_invoice_accounting_summary_snapshots %}

    {{
        config(
          strategy='timestamp',
          unique_key='revenue_snapshot_id',
          updated_at='incrementalrefreshdate',
        )
    }}
    
    SELECT
        -- Create composite key from available fields in new schema
        revenueaccountingperiodid || '-' || revenuecontractlineid || '-' || revenuecontractid || '-' || revenueaccounttypeid AS revenue_snapshot_id,
        *
    FROM {{ source('zuora_revenue_share','zuora_revenue_invoice_accounting_summary') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY revenue_snapshot_id ORDER BY incrementalrefreshdate DESC) = 1

{% endsnapshot %}