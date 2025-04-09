-- Query to only compare SUM of a measure in production and new schema

set (model_a, model_b, measure_column) = (
    'DNEL_PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'net_arr'
);

select 
    (select sum(identifier($measure_column)) from identifier($model_a) ) as new_sum,
    (select sum(identifier($measure_column)) from identifier($model_b) ) as production_sum,
    production_sum - new_sum as absolute_difference,
    case 
        when new_sum = 0 then null
        else round((production_sum - new_sum) / new_sum * 100, 2)
    end as percentage_difference;
