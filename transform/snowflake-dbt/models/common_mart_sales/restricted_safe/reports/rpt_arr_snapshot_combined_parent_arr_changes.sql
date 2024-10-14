{{ simple_cte([
    ('rpt_arr_snapshot_combined','rpt_arr_snapshot_combined')
]) }},

, parent_arr AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      SUM(arr)                                   AS parent_arr,
      SUM(quantity)                              AS parent_quantity,
    FROM rpt_arr_snapshot_combined
    {{ dbt_utils.group_by(n=2) }}

, delta_changes as (

    Select a.arr_month,
    a.dim_parent_crm_account_id,
    a.parent_arr,
    a.parent_quantity,
    a.parent_arr-m.parent_arr as parent_arr_mom,
    a.parent_arr-b.parent_arr as parent_arr_qoq,
    a.parent_arr-c.parent_arr as parent_arr_yoy,
    a.parent_quantity-m.parent_quantity as parent_quantity_mom,
    a.parent_quantity-b.parent_quantity as parent_quantity_qoq,
    a.parent_quantity-c.parent_quantity as parent_quantity_yoy
    from parent_arr a 
    left join parent_arr m
    on a.dim_parent_crm_account_id=m.dim_parent_crm_account_id
    and m.arr_month=DATEADD('month',-1,a.arr_month)
    left join parent_arr b
    on a.dim_parent_crm_account_id=b.dim_parent_crm_account_id
    and b.arr_month=DATEADD('month',-3,a.arr_month)
    left join parent_arr c
    on a.dim_parent_crm_account_id=c.dim_parent_crm_account_id
    and c.arr_month=DATEADD('month',-12,a.arr_month)
)


Select * 
from delta_changes
