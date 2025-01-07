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
    LIMIT 100

), final_opportunities AS (

    SELECT

      -- TO DO: decide whether we want a separate surrogate key from the dim_crm_opportunity_id natural key


      -- Primary key
      prep_crm_opportunity.dim_crm_opportunity_id
      
      -- Descriptive columns
      prep_crm_opportunity.opportunity_name


      -- more columns to be added


    FROM prep_crm_opportunity
)
SELECT *
FROM final_opportunities