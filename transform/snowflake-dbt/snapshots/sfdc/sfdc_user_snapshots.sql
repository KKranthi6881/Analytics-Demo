{% snapshot sfdc_user_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='systemmodstamp',
          invalidate_hard_deletes=True,
        )
    }}
    
    SELECT *
    FROM {{ source('salesforce', 'user') }}
    
{% endsnapshot %}
