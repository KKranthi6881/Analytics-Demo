with actuals AS (

  SELECT 
    DIM_ORDER_TYPE_ID,
    DIM_SALES_QUALIFIED_SOURCE_ID,
    DIM_CRM_CURRENT_ACCOUNT_SET_HIERARCHY_SK,
    ACTUAL_DATE,
    ACTUAL_DATE_ID,
    FISCAL_QUARTER_NAME_FY,
    FISCAL_YEAR,
    new_logo_count,
    SUM(NET_ARR_PIPELINE_CREATED)                                       AS net_arr_pipeline_created,
    SUM(BOOKED_NET_ARR)                                                 AS booked_net_arr,
    SUM(FIRST_ORDER_BOOKED_DEALS)                                       AS booked_new_logo_count,
    SUM(SAO_NET_ARR)                                                    AS sao_net_arr,
    SUM(SAO_COUNT)                                                      AS sao_count,
    SUM(FIRST_ORDER_OPEN_1PLUS_SAOS)                                    AS open_1plus_sao_count,
    SUM(FIRST_ORDER_OPEN_1PLUS_SAOS_CLOSING_CURRENT_FISCAL_QUARTER)     AS open_1plus_saos_closing_current_fiscal_quarter_count,
    SUM(first_order_open_1plus_saos_closing_current_fiscal_year)        AS open_1plus_saos_closing_current_fiscal_year_count
  FROM {{ ref('rpt_gtm_crm_actuals') }}
  WHERE new_logo_count != 0
  GROUP BY 1,2,3,4,5,6,7,8

)

SELECT * 
FROM actuals