{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('rpt_premium_ultimate_journey_current_state', 'rpt_premium_ultimate_journey_current_state')
]) }}

-- Create milestone events from all relevant dates
, milestone_events AS (
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Premium Purchase' AS stage_name,
    first_premium_date AS event_date,
    1 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_premium_date IS NOT NULL
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Premium Ramped' AS stage_name,
    first_premium_ramped_date AS event_date,
    2 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_premium_ramped_date IS NOT NULL
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Premium Expansion' AS stage_name,
    first_premium_expansion_date AS event_date,
    3 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_premium_expansion_date IS NOT NULL
      AND DATEDIFF(day, first_premium_date, first_premium_expansion_date) >= 90
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Ultimate Consideration' AS stage_name,
    -- Take earliest consideration indicator
    LEAST(
      COALESCE(first_ultimate_trial_date, '9999-12-31'),
      COALESCE(first_security_feature_date, '9999-12-31'),
      COALESCE(first_ultimate_opportunity_created_date, '9999-12-31'),
      COALESCE(first_ultimate_campaign_date, '9999-12-31'),
      COALESCE(first_ultimate_event_created_date, '9999-12-31')
    ) AS event_date,
    4 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_ultimate_trial_date IS NOT NULL
      OR first_security_feature_date IS NOT NULL
      OR first_ultimate_opportunity_created_date IS NOT NULL
      OR first_ultimate_campaign_date IS NOT NULL
      OR first_ultimate_event_created_date IS NOT NULL
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Ultimate Purchase' AS stage_name,
    first_ultimate_date AS event_date,
    5 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_ultimate_date IS NOT NULL
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Ultimate Onboarding' AS stage_name,
    first_security_feature_date AS event_date, -- Using first security feature date for onboarding entry
    6 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE first_ultimate_date IS NOT NULL
    AND first_security_feature_date IS NOT NULL
    AND security_ramped_date IS NULL -- Only include if they haven't reached ramped yet
  
  UNION ALL
  
  SELECT 
    dim_crm_account_id,
    crm_account_name,
    'Ultimate Ramped' AS stage_name,
    security_ramped_date AS event_date,
    7 AS stage_sequence
  FROM rpt_premium_ultimate_journey_current_state
  WHERE security_ramped_date IS NOT NULL
)

-- Rank stages by date for each account to handle multiple stages on same date
, ranked_stages AS (
  SELECT
    dim_crm_account_id,
    crm_account_name,
    stage_name,
    event_date,
    stage_sequence,
    ROW_NUMBER() OVER (
      PARTITION BY dim_crm_account_id 
      ORDER BY event_date, stage_sequence
    ) AS event_order
  FROM milestone_events
  WHERE event_date IS NOT NULL
)

-- Create stage history with entry and exit dates
, stage_history AS (
  SELECT
    ranked_stages.dim_crm_account_id,
    ranked_stages.crm_account_name,
    ranked_stages.stage_name,
    ranked_stages.event_date AS entry_date,
    CASE
      -- Set exit_date to NULL when it's the latest stage for the account
      WHEN LEAD(ranked_stages.event_date) OVER (
        PARTITION BY ranked_stages.dim_crm_account_id 
        ORDER BY ranked_stages.event_order
      ) IS NULL THEN NULL
      -- Otherwise use the next stage's entry date
      ELSE LEAD(ranked_stages.event_date) OVER (
        PARTITION BY ranked_stages.dim_crm_account_id 
        ORDER BY ranked_stages.event_order
      )
    END AS exit_date,
    ranked_stages.stage_sequence,
    ranked_stages.event_order,
    LEAD(ranked_stages.stage_name) OVER (
      PARTITION BY ranked_stages.dim_crm_account_id 
      ORDER BY ranked_stages.event_order
    ) AS next_stage,
    rpt_premium_ultimate_journey_current_state.journey_stage AS current_journey_stage,
    rpt_premium_ultimate_journey_current_state.current_tier,
    (LEAD(ranked_stages.event_date) OVER (
      PARTITION BY ranked_stages.dim_crm_account_id 
      ORDER BY ranked_stages.event_order
    ) IS NULL) AS is_current_stage,
    rpt_premium_ultimate_journey_current_state.deployment_types,
    rpt_premium_ultimate_journey_current_state.deployment_type_count
  FROM ranked_stages
  JOIN rpt_premium_ultimate_journey_current_state 
    ON ranked_stages.dim_crm_account_id = rpt_premium_ultimate_journey_current_state.dim_crm_account_id
)

-- Final output with days in stage calculation
, final AS (
  SELECT
      dim_crm_account_id,
      crm_account_name,
      stage_name,
      entry_date,
      exit_date,
      CASE
        -- Calculate days_in_stage for completed stages
        WHEN exit_date IS NOT NULL THEN DATEDIFF(day, entry_date, exit_date)
        -- For current stage, calculate days from entry_date to current_date
        ELSE DATEDIFF(day, entry_date, CURRENT_DATE())
      END AS days_in_stage,
      stage_sequence,
      next_stage,
      current_journey_stage,
      current_tier,
      is_current_stage,
      deployment_types,
      deployment_type_count
  FROM stage_history
)

SELECT * FROM final