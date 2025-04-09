-- Query to compare SUM of a measure column grouped by a dimension between two models

set (model_a, model_b, measure_column, group_by_column) = (
    'DNEL_PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'net_arr',
    'report_segment'
    
);

with model_a_counts as (
    select 
        COALESCE(identifier($group_by_column), 'UNKNOWN') as group_value,
        -- count(*) as row_count,
        sum(identifier($measure_column)) as measure_sum
    from identifier($model_a)
    group by 1
),
model_b_counts as (
    select 
        COALESCE(identifier($group_by_column), 'UNKNOWN') as group_value,
        -- count(*) as row_count,
        sum(identifier($measure_column)) as measure_sum
    from identifier($model_b)
    group by 1
)

select 
    coalesce(a.group_value, b.group_value) as kpi_name,
    nvl(a.measure_sum, 0) as new_sum,
    nvl(b.measure_sum, 0) as prod_sum,
    nvl(b.measure_sum, 0) - nvl(a.measure_sum, 0) as sum_difference,
    case 
        when nvl(a.measure_sum, 0) = 0 then null
        else round((nvl(b.measure_sum, 0) - nvl(a.measure_sum, 0)) / nullif(a.measure_sum, 0) * 100, 4)
    end as percentage_difference
from model_a_counts a
full outer join model_b_counts b on 
    COALESCE(TRIM(a.group_value), 'UNKNOWN') = COALESCE(TRIM(b.group_value), 'UNKNOWN')
order by abs(percentage_difference) desc nulls last, abs(sum_difference) desc;
