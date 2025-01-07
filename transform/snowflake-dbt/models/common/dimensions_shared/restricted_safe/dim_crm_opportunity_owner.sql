{{ config(
    tags=["six_hourly"]
) }}

{{ config({
    "post-hook": "{{ missing_member_column(primary_key = 'dim_crm_opportunity_id') }}"
    })
}}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    limit 100

), opportunity_owners AS (

    SELECT 

      -- TO DO: Plan A = check whether we can pull from dim_crm_user, in which case potentially we wouldn't need a separate dimension. Could just use that for the mart table

      -- Keys
      {{ dbt_utils.generate_surrogate_key(['dim_crm_user_id', 'crm_business_dev_rep_id', 'crm_sales_dev_rep_id', 'opportunity_owner_role']) }} AS dim_crm_opportunity_owner_sk, -- TBD if other columns required for unique values
      dim_crm_user_id AS owner_id, -- renaming to have consistent downstream use
      crm_business_dev_rep_id,
      crm_sales_dev_rep_id,

      -- Descriptive columns
      iqm_submitted_by_role,
      opportunity_development_representative,
      opportunity_owner,
      opportunity_owner_department,
      opportunity_owner_manager,
      opportunity_owner_role,
      opportunity_owner_title,
      primary_solution_architect,
      sdr_or_bdr
      
    FROM prep_crm_opportunity

)
SELECT *
FROM opportunity_owners