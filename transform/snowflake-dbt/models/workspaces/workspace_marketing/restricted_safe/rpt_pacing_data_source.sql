{{ config(materialized='table') }}

{{ simple_cte([
    ('dim_date','dim_date'),
    ('rpt_sales_dev_activity','rpt_sales_dev_activity'),
    ('rpt_marketing_generated_pipeline', 'rpt_marketing_generated_pipeline')
  ]) 
}}

, dim_date AS (

    SELECT
        date_day,
        day_of_fiscal_quarter,
        fiscal_quarter_name_fy
    FROM dim_date
    WHERE date_day >= '2024-02-01'
      AND date_day <= CURRENT_DATE

), new_mqls AS (

    SELECT
        first_mql_date AS kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        COUNT(DISTINCT worked_mql_person_id) AS mqls_value
    FROM rpt_sales_dev_activity
    WHERE first_mql_date >= '2024-02-01'
    GROUP BY 1,2,3,4,5

), fo_saos AS (

    SELECT
        stage_1_discovery_date AS kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        COUNT(DISTINCT sales_accepted_opportunity_id) AS fo_saos_value
    FROM rpt_sales_dev_activity
    WHERE stage_1_discovery_date >= '2024-02-01'
        AND new_logo_count <> 0
	    AND sales_qualified_source_name = 'SDR Generated'
    GROUP BY 1,2,3,4,5

), sdr_for_pipeline_saos AS (

    SELECT
        stage_1_discovery_date AS kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        COUNT(DISTINCT sdr_sao_id) AS fo_sdr_saos_value
    FROM rpt_sales_dev_activity
    WHERE stage_1_discovery_date >= '2024-02-01'
        AND new_logo_count <> 0
    GROUP BY 1,2,3,4,5

), marketing_generated_pipeline AS (

    SELECT
        pipeline_created_date AS kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        SUM(gitlab_model_net_arr) AS mgp_value
    FROM rpt_marketing_generated_pipeline
    WHERE is_net_arr_pipeline_created
        AND pipeline_created_date >= '2024-02-01'
        AND is_mgp_opportunity
    GROUP BY 1,2,3,4,5

), pipeline_prep AS (

  SELECT DISTINCT
      pipeline_created_date AS kpi_date,
      report_geo,
      report_region,
      sales_qualified_source_name,
      order_type,
      dim_crm_opportunity_id,
      pipeline_net_arr
  FROM rpt_sales_dev_activity
  WHERE pipeline_created_date >= '2024-02-01'
    
), pipeline_generated AS (

    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        SUM(pipeline_net_arr) AS pipeline_value
    FROM pipeline_prep
    GROUP BY 1,2,3,4,5

), unioned AS (

    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        mqls_value,
        NULL AS fo_saos_value,
        NULL AS fo_sdr_saos_value,
        NULL AS mgp_value,
        NULL AS pipeline_value
    FROM new_mqls
    UNION ALL
    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        NULL AS mqls_value,
        fo_saos_value,
        NULL AS fo_sdr_saos_value,
        NULL AS mgp_value,
        NULL AS pipeline_value
    FROM fo_saos
    UNION ALL
    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        NULL AS mqls_value,
        NULL AS fo_saos_value,
        fo_sdr_saos_value,
        NULL AS mgp_value,
        NULL AS pipeline_value
    FROM sdr_for_pipeline_saos
    UNION ALL
    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        NULL AS mqls_value,
        NULL AS fo_saos_value,
        NULL AS fo_sdr_saos_value,
        mgp_value,
        NULL AS pipeline_value
    FROM marketing_generated_pipeline
    UNION ALL
    SELECT
        kpi_date,
        report_geo,
        report_region,
        sales_qualified_source_name,
        order_type,
        NULL AS mqls_value,
        NULL AS fo_saos_value,
        NULL AS fo_sdr_saos_value,
        NULL AS mgp_value,
        pipeline_value
    FROM pipeline_generated

), new_final AS (

  SELECT
    dim_date.fiscal_quarter_name_fy,
    dim_date.day_of_fiscal_quarter,
    unioned.report_geo,
    unioned.report_region,
    unioned.sales_qualified_source_name,
    unioned.order_type,
    unioned.mqls_value,
    unioned.fo_saos_value,
    unioned.fo_sdr_saos_value,
    unioned.mgp_value,
    unioned.pipeline_value
  FROM dim_date
  LEFT JOIN unioned
    ON dim_date.date_day=unioned.kpi_date

)

SELECT
    fiscal_quarter_name_fy,
    SUM(mqls_value) AS mqls,
    SUM(fo_saos_value) AS fo_saos,
    SUM(fo_sdr_saos_value) AS fo_sdr_saos,
    SUM(mgp_value) AS mgp,
    SUM(pipeline_value) AS pipeline
FROM new_final
GROUP BY 1
ORDER BY 1 ASC