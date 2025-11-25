{% snapshot customers_db_community_program_proxy_id_verifications_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='updated_at',
        )
    }}

    SELECT *
    FROM {{ source('customers', 'customers_db_community_program_proxy_id_verifications') }}
    -- For records with same updated_at (duplicate loads of same data state), keep first arrival
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY id, updated_at 
        ORDER BY _uploaded_at ASC
    ) = 1

{% endsnapshot %}
