{% snapshot sfdc_zqu_quote_snapshots %}

    {{
        config(
          unique_key='id',
          strategy='check',
          check_cols='all',
        )
    }}

    SELECT *
    FROM {{ source('salesforce', 'zqu_quote') }}

{% endsnapshot %}
