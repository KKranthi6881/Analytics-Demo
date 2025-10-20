{{ simple_cte([
    ('dim_date','dim_date'),
    ('mart_sales_funnel_target_daily', 'mart_sales_funnel_target_daily'),
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot'),
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot'),
    ('rpt_starting_pipeline_movement', 'rpt_starting_pipeline_movement')
]) }},


rpt_crm_opportunity_pipeline_snapshot_role_level AS (

    SELECT DISTINCT
      report_role_level_1 AS role_level_1,
      report_role_level_2 AS role_level_2,
      report_role_level_3 AS role_level_3,
      report_geo_pubsec_segment
    from rpt_crm_opportunity_pipeline_snapshot

),

rpt_crm_opportunity_pipeline_snapshot_order_type as (

    select distinct ORDER_TYPE_GROUPED
    from rpt_crm_opportunity_pipeline_snapshot

),

rpt_crm_opportunity_pipeline_snapshot_sqs as (
    select distinct sdr_sqs_or_not
    from rpt_crm_opportunity_pipeline_snapshot

),


rpt_crm_opportunity_pipeline_snapshot_combinations as (

    select
        rpt_crm_opportunity_pipeline_snapshot_role_level.role_level_1,
        rpt_crm_opportunity_pipeline_snapshot_role_level.role_level_2,
        rpt_crm_opportunity_pipeline_snapshot_role_level.role_level_3,
        rpt_crm_opportunity_pipeline_snapshot_role_level.report_geo_pubsec_segment,

        rpt_crm_opportunity_pipeline_snapshot_order_type.order_type_grouped,
        rpt_crm_opportunity_pipeline_snapshot_sqs.sdr_sqs_or_not as sales_qualified_source_name,

        dim_date.FISCAL_QUARTER_NAME_FY as fiscal_quarter_name,
        dim_date.DATE_ACTUAL as date,

        DATEDIFF(quarter,dim_date.first_day_of_fiscal_quarter, dim_date.current_first_day_of_fiscal_quarter) as relative_quarter,
        -- dim_date.week_of_fiscal_quarter,
        dim_date.week_of_fiscal_quarter_normalised as week_of_fiscal_quarter,
        dim_date.current_week_of_fiscal_quarter_normalised as current_week_of_fiscal_quarter_normalised,
        dim_date.day_of_fiscal_quarter_normalised as day_of_fiscal_quarter,
        dim_date.current_day_of_fiscal_quarter_normalised as current_day_of_fiscal_quarter_normalised,


    from dim_date
    cross join rpt_crm_opportunity_pipeline_snapshot_role_level
    cross join rpt_crm_opportunity_pipeline_snapshot_order_type
    cross join rpt_crm_opportunity_pipeline_snapshot_sqs

    where
        date_actual > dateadd('day', 1, (select min(pipeline_created_date) from rpt_crm_opportunity_pipeline_snapshot))
        and date_actual <= (select max(pipeline_created_date) from rpt_crm_opportunity_pipeline_snapshot)

),

target_scaffold as (

    select distinct
    crm_user_role_level_1 as role_level_1,
    crm_user_role_level_2 as role_level_2,
    crm_user_role_level_3 as role_level_3,
    CASE WHEN crm_user_role_level_2 = 'AMER_PUBSEC' then 'AMER-PUBSEC' else crm_user_role_level_1 end as report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    d.fiscal_quarter_name_fy as fiscal_quarter_name,
    d.date_actual as date,
    DATEDIFF(quarter,d.first_day_of_fiscal_quarter,d.current_first_day_of_fiscal_quarter) as relative_quarter,
    d.week_of_fiscal_quarter_normalised as week_of_fiscal_quarter,
    --d.week_of_fiscal_quarter_normalised,
    d.current_week_of_fiscal_quarter_normalised as current_week_of_fiscal_quarter_normalised,
    d.day_of_fiscal_quarter_normalised as day_of_fiscal_quarter,
    d.current_day_of_fiscal_quarter_normalised as current_day_of_fiscal_quarter_normalised
    from mart_sales_funnel_target_daily t
    left join dim_date d
      ON t.target_date = d.date_actual
    where d.fiscal_year = d.current_fiscal_year


),


mart_crm_opportunity_daily_snapshot_role_level as (

    select distinct
        report_role_level_1 as role_level_1,
        report_role_level_2 as role_level_2,
        report_role_level_3 as role_level_3,
        report_geo_pubsec_segment
    from mart_crm_opportunity_daily_snapshot

),

mart_crm_opportunity_daily_snapshot_order_type as (

    select distinct ORDER_TYPE
    from mart_crm_opportunity_daily_snapshot

),

mart_crm_opportunity_daily_snapshot_sqs as (
    select distinct SALES_QUALIFIED_SOURCE_NAME
    from mart_crm_opportunity_daily_snapshot

),


mart_crm_opportunity_daily_snapshot_combinations as (

    select
        mart_crm_opportunity_daily_snapshot_role_level.role_level_1,
        mart_crm_opportunity_daily_snapshot_role_level.role_level_2,
        mart_crm_opportunity_daily_snapshot_role_level.role_level_3,
        mart_crm_opportunity_daily_snapshot_role_level.report_geo_pubsec_segment,

        mart_crm_opportunity_daily_snapshot_order_type.order_type as order_type_grouped,
        mart_crm_opportunity_daily_snapshot_sqs.sales_qualified_source_name,

        dim_date.FISCAL_QUARTER_NAME_FY as fiscal_quarter_name,
        dim_date.DATE_ACTUAL as date,

        DATEDIFF(quarter,dim_date.first_day_of_fiscal_quarter, dim_date.current_first_day_of_fiscal_quarter) as relative_quarter,
        --dim_date.week_of_fiscal_quarter,
        dim_date.week_of_fiscal_quarter_normalised as week_of_fiscal_quarter,
        dim_date.current_week_of_fiscal_quarter_normalised as current_week_of_fiscal_quarter_normalised,
        dim_date.day_of_fiscal_quarter_normalised as day_of_fiscal_quarter,
        dim_date.current_day_of_fiscal_quarter_normalised as current_day_of_fiscal_quarter_normalised


    from dim_date
    cross join mart_crm_opportunity_daily_snapshot_role_level
    cross join mart_crm_opportunity_daily_snapshot_order_type
    cross join mart_crm_opportunity_daily_snapshot_sqs

    where dim_date.first_day_of_fiscal_quarter >= DATEADD('quarter', -6, current_first_day_of_fiscal_quarter)

),

week_minus_one_q1_scaffold as (

    select distinct
        report_role_level_1 as role_level_1,
        report_role_level_2 as role_level_2,
        report_role_level_3 as role_level_3,
        report_geo_pubsec_segment,
        null as order_type_grouped,
        sales_qualified_source_name,
        close_fiscal_quarter_name as fiscal_quarter_name,
        NULL as date,  -- No specific date for week -1
        NULL as relative_quarter,  -- Can calculate if needed
        -1 as week_of_fiscal_quarter,
        NULL as current_week_of_fiscal_quarter_normalised,
        NULL as day_of_fiscal_quarter,
        NULL as current_day_of_fiscal_quarter_normalised
    from rpt_starting_pipeline_movement
    where week_of_fiscal_quarter_normalised = -1
        and close_fiscal_quarter_name like '%-Q1'  -- Only Q1 quarters need this fix
),

union_all as (

select * from rpt_crm_opportunity_pipeline_snapshot_combinations
union
select * from target_scaffold
union
select * from mart_crm_opportunity_daily_snapshot_combinations
union
select * from week_minus_one_q1_scaffold

)

select * from union_all
