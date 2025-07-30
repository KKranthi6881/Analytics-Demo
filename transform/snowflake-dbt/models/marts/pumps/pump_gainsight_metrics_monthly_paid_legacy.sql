{{
config(
  materialized='view',
  tags=["product", "mnpi_exception"],
  alias='pump_gainsight_metrics_monthly_paid'
)
}}

SELECT *
FROM {{ ref('pump_gainsight_metrics_monthly_paid') }}
