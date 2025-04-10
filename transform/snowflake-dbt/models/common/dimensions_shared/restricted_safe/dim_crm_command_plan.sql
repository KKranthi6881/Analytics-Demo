{{ config(
    tags=["six_hourly"],
    materialized="incremental",
    unique_key="dim_crm_command_plan_sk",
    on_schema_change="sync_all_columns"
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}

    {% if is_incremental() %}
    -- On incremental runs, only process records updated since the last run
    WHERE dbt_updated_at >= DATEADD('hour', -10, CURRENT_TIMESTAMP())

    {% endif %}

),

{% if is_incremental() %}
-- On incremental runs, get existing records from the target table
existing_records AS (
    SELECT *
    FROM {{ this }}
),
{% endif %}

distinct_values AS (

  SELECT DISTINCT
    -- Discovery and Qualification
    cp_why_do_anything_at_all,
    cp_why_now,
    cp_identify_pain,
    cp_metrics,
    cp_value_driver,
    cp_why_gitlab,

    -- Stakeholder Analysis
    cp_champion,
    cp_economic_buyer,
    cp_partner,

    -- Decision Making Process
    cp_decision_process,
    cp_decision_criteria,
    cp_paper_process,

    -- Use Cases & Assistance
    cp_use_cases,
    cp_help,

    -- Deal Execution
    cp_close_plan,
    cp_review_notes,

    -- Risk and Overall Assessment  
    cp_risks,
    cp_score

  FROM prep_crm_opportunity

),

distinct_values_with_sk AS (
    SELECT
      {{ dbt_utils.generate_surrogate_key(get_opportunity_command_plan_fields()) }} AS dim_crm_command_plan_sk,
      *
    FROM distinct_values
),

final AS (
    {% if is_incremental() %}
    -- For incremental approach: get existing records not affected by this update
    SELECT * 
    FROM existing_records
    WHERE dim_crm_command_plan_sk NOT IN (SELECT dim_crm_command_plan_sk FROM distinct_values_with_sk)
    
    UNION ALL
    
    -- Add new distinct combinations
    SELECT * 
    FROM distinct_values_with_sk
    {% else %}
    -- For full refresh: use all distinct values plus add a missing member
    SELECT * 
    FROM distinct_values_with_sk
    
    UNION ALL
    
    -- Missing member row
    SELECT
      MD5('-1')                                  AS dim_crm_command_plan_sk,
      'Missing cp_why_do_anything_at_all'        AS cp_why_do_anything_at_all,
      'Missing cp_why_now'                       AS cp_why_now,
      'Missing cp_identify_pain'                 AS cp_identify_pain,
      'Missing cp_metrics'                       AS cp_metrics,
      'Missing cp_value_driver'                  AS cp_value_driver,
      'Missing cp_why_gitlab'                    AS cp_why_gitlab,
      'Missing cp_champion'                      AS cp_champion,
      'Missing cp_economic_buyer'                AS cp_economic_buyer,
      'Missing cp_partner'                       AS cp_partner,
      'Missing cp_decision_process'              AS cp_decision_process,
      'Missing cp_decision_criteria'             AS cp_decision_criteria,
      'Missing cp_paper_process'                 AS cp_paper_process,
      'Missing cp_use_cases'                     AS cp_use_cases,
      'Missing cp_help'                          AS cp_help,
      'Missing cp_close_plan'                    AS cp_close_plan,
      'Missing cp_review_notes'                  AS cp_review_notes,
      'Missing cp_risks'                         AS cp_risks,
      NULL                                       AS cp_score
    {% endif %}
)

SELECT *
FROM final