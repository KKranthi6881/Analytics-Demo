{{
  config(
    materialized='view',
    tags=["mnpi_exception"],
    alias='pump_sfdc_seat_utilization'
  )
}}
SELECT *
FROM {{ ref('pump_sfdc_seat_utilization') }}
