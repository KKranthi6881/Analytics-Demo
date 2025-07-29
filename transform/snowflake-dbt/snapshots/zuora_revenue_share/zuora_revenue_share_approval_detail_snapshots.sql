{% snapshot zuora_revenue_share_approval_detail_snapshots %}

{{
        config(
          strategy='timestamp',
          unique_key="snapshot_id",
          updated_at='incrementalrefreshdate',
        )
    }}

  SELECT
    *,
    revenuecontractid || '-' || rcapproverid || '-' || COALESCE(approvalstatus, '_') AS snapshot_id
  FROM {{ source('zuora_revenue_share', 'zuora_revenue_share_approval_detail') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY rcapproverid, approversequence, approvalruleid ORDER BY incrementalrefreshdate DESC) = 1

{% endsnapshot %}
