{% snapshot customers_db_trials_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='timestamp',
          updated_at='updated_at',
        )
    }}
    
    WITH source AS (

      SELECT *
      FROM {{ ref('customers_db_trials_dedupe_source')}}

    )

    SELECT *
    FROM source
    
{% endsnapshot %}