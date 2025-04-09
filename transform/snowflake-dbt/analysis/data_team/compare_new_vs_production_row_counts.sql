-- Compare total row counts between two models

set (model_a, model_b) = (
  
    '"23192-FCT-CRM-OPPORTUNITY-V2-MIGRATION-MART-CRM-OPPORTUNITY-STAMPED-HIERARCHY-HIST_PROD".RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST'

);

with model_a_count as (
    select count(*) as row_count
    from identifier($model_a)
),
model_b_count as (
    select count(*) as row_count
    from identifier($model_b)
)

select 
    a.row_count as new_count,
    b.row_count as production_count,
    b.row_count - a.row_count as absolute_difference,
    case 
        when a.row_count = 0 then null
        else round((b.row_count - a.row_count) / a.row_count * 100, 2)
    end as percentage_difference
from model_a_count a
cross join model_b_count b;

