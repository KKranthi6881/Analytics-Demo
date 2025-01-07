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
      prep_crm_opportunity.dim_crm_opportunity_id, 
      
      -- Descriptive columns
      prep_crm_opportunity.opportunity_name,
      prep_crm_opportunity.generated_source,
      prep_crm_opportunity.lead_source,
      prep_crm_opportunity.net_new_source_categories,
      prep_crm_opportunity.sales_path,
      prep_crm_opportunity.sales_type,
      prep_crm_opportunity.subscription_type,
      prep_crm_opportunity.source_buckets,
      prep_crm_opportunity.sdr_pipeline_contribution,
      prep_crm_opportunity.stage_name,
      prep_crm_opportunity.sa_tech_evaluation_close_status,
      prep_crm_opportunity.deal_path

      -- more columns to be added


    FROM prep_crm_opportunity
)
SELECT *
FROM final_opportunities