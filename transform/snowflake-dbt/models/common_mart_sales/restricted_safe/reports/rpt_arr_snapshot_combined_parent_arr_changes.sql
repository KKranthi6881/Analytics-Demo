{{ simple_cte([
    ('rpt_arr_snapshot_combined','rpt_arr_snapshot_combined')
]) }}

, parent_arr AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      SUM(arr)                                   AS parent_arr,
      SUM(quantity)                              AS parent_quantity,
    FROM rpt_arr_snapshot_combined
    {{ dbt_utils.group_by(n=2) }}
)

, delta_changes as (

    Select main.arr_month,
    main.dim_parent_crm_account_id,
    main.parent_arr,
    main.parent_quantity,
    (main.parent_arr-month.parent_arr) as parent_arr_delta_month,
    (main.parent_arr-quarter.parent_arr) as parent_arr_delta_quarter,
    (main.parent_arr-year.parent_arr) as parent_arr_delta_year,
    (main.parent_quantity-month.parent_quantity) as parent_quantity_delta_month,
    (main.parent_quantity-quarter.parent_quantity) as parent_quantity_delta_quarter,
    (main.parent_quantity-year.parent_quantity) as parent_quantity_delta_year
    from parent_arr main 
    left join parent_arr month
    on a.dim_parent_crm_account_id=m.dim_parent_crm_account_id
    and m.arr_month=DATEADD('month',-1,a.arr_month)
    left join parent_arr quarter
    on a.dim_parent_crm_account_id=b.dim_parent_crm_account_id
    and b.arr_month=DATEADD('month',-3,a.arr_month)
    left join parent_arr year
    on a.dim_parent_crm_account_id=c.dim_parent_crm_account_id
    and c.arr_month=DATEADD('month',-12,a.arr_month)
)


Select * 
from delta_changes
