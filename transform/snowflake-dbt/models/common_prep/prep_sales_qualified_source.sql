{{ config(
    tags=["mnpi_exception"]
) }}

WITH source_data AS (

    SELECT *
    FROM {{ref('sfdc_opportunity_source')}}
    WHERE sales_qualified_source IS NOT NULL
      AND NOT is_deleted

), sheetload AS (

    SELECT DISTINCT
      CASE -- clean text input
        WHEN TRIM(REGEXP_REPLACE(LOWER(sales_qualified_source), '\\s+', ' ')) = 'non-sdr generated'
          THEN 'non-SDR Generated'
        ELSE sales_qualified_source
      END                                                                          AS sales_qualified_source,
      {{ sales_qualified_source_grouped('sales_qualified_source') }}               AS sales_qualified_source_grouped,
      {{ sqs_bucket_engagement('sales_qualified_source') }}                        AS sqs_bucket_engagement
    FROM {{ref('sheetload_sales_targets_source')}}
    WHERE sales_qualified_source IS NOT NULL

), unioned AS (

    SELECT DISTINCT
      MD5(CAST(COALESCE(CAST(sales_qualified_source AS varchar), '') AS varchar))  AS dim_sales_qualified_source_id,
      sales_qualified_source                                                       AS sales_qualified_source_name,
      sales_qualified_source_grouped                                               AS sales_qualified_source_grouped,
      sqs_bucket_engagement
    FROM source_data

    UNION

    SELECT
      MD5(CAST(COALESCE(CAST(sales_qualified_source AS varchar), '') AS varchar))  AS dim_sales_qualified_source_id,
      sales_qualified_source                                                       AS sales_qualified_source_name,
      sales_qualified_source_grouped                                               AS sales_qualified_source_grouped,
      sqs_bucket_engagement
    FROM sheetload

    UNION ALL

    SELECT
      MD5('-1')                                                                    AS dim_sales_qualified_source_id,
      'Missing sales_qualified_source_name'                                        AS sales_qualified_source_name,
      'Web Direct Generated'                                                       AS sales_qualified_source_grouped,
      'Co-sell'                                                                    AS sqs_bucket_engagement



)

{{ dbt_audit(
    cte_ref="unioned",
    created_by="@mcooperDD",
    updated_by="@chrissharp",
    created_date="2020-10-26",
    updated_date="2025-01-22"
) }}
