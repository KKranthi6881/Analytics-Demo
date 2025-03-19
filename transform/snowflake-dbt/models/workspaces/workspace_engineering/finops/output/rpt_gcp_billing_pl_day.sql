{{ config(
    materialized='table',
    )
}}


SELECT *
FROM {{ref('rpt_gcp_billing_line_item_with_lookback')}}

