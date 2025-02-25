{{ config({
        "materialized": "table",
        "transient": false,
        "alias": "mart_arr_all_weekly"
    })
}}

{{ mart_arr_source('fct_mrr_weekly_with_zero_dollar_charges') }},

final AS (
  SELECT
    joined.date_actual AS arr_week,
    {{ mart_arr_with_zero_dollar_charges_fields('joined') }}
    joined.parent_crm_account_sales_segment_legacy
  FROM joined
)

SELECT *
FROM final
