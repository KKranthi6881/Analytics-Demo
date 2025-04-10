{{ config(
    tags=["six_hourly"],
    materialized="incremental",
    unique_key="dim_crm_command_plan_sk",
    on_schema_change="sync_all_columns",
    incremental_strategy="merge"
) }}

WITH prep_crm_opportunity AS (
    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    {% if is_incremental() %}

    WHERE dbt_updated_at >= DATEADD('day', -1, CURRENT_TIMESTAMP)

    {% endif %}
),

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

{% if is_incremental() %}
-- Only include records that don't already exist in the target on incremental runs
distinct_values_with_key AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(get_opportunity_command_plan_fields()) }} AS dim_crm_command_plan_sk,
        *
    FROM distinct_values
    WHERE dim_crm_command_plan_sk NOT IN (
        SELECT dim_crm_command_plan_sk FROM {{ this }})
),
{% else %}
distinct_values_with_key AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(get_opportunity_command_plan_fields()) }} AS dim_crm_command_plan_sk,
        *
    FROM distinct_values
),
{% endif %}

final AS (

-- Final output
SELECT * FROM distinct_values_with_key

{% if not is_incremental() %}
UNION ALL

-- Missing member info (only included in full refresh)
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