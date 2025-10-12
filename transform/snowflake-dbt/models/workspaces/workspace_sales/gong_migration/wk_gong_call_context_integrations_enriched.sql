{{
  config(
    materialized='table',
    description='Enriched call context integration data recreated from Gong Cloud sources to replace gong_call_context_integration_source'
  )
}}

WITH calls AS (
  SELECT 
    conversation_id,
    conversation_key
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Get conversation contexts which contain integration information
conversation_contexts AS (
  SELECT *
  FROM {{ ref('gong_cloud_conversation_contexts_source') }}
  WHERE NOT is_deleted
),

-- Get CRM mappings for additional context
user_crm_ids AS (
  SELECT *
  FROM {{ ref('gong_cloud_user_crm_ids_source') }}
  WHERE NOT is_deleted
),

enriched_context_integrations AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_context_integration_source structure)
    calls.conversation_id::NUMBER AS call_id,
    cc.object_id,
    cc.object_type AS name,
    
    -- Additional enriched fields from Gong Data Cloud
    calls.conversation_key,
    cc.fields_snapshot,
    cc.mapped_fields_snapshot,
    cc.real_run_time,
    
    -- Integration system information
    CASE 
      WHEN cc.object_type ILIKE '%salesforce%' THEN 'Salesforce'
      WHEN cc.object_type ILIKE '%hubspot%' THEN 'HubSpot'
      WHEN cc.object_type ILIKE '%crm%' THEN 'CRM'
      ELSE 'Unknown'
    END AS integration_system,
    
    -- Extract specific field information from snapshots
    cc.fields_snapshot:account_name::STRING AS account_name,
    cc.fields_snapshot:opportunity_name::STRING AS opportunity_name,
    cc.fields_snapshot:contact_name::STRING AS contact_name,
    cc.mapped_fields_snapshot:deal_stage::STRING AS deal_stage,
    cc.mapped_fields_snapshot:deal_amount::NUMBER AS deal_amount,
    
    -- Timing information
    cc.real_run_time AS timing,
    
    -- Systems array (reconstructed)
    ARRAY_CONSTRUCT(cc.object_type) AS systems,
    
    -- Metadata
    cc.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM calls
  INNER JOIN conversation_contexts cc 
    ON calls.conversation_key = cc.conversation_key
  WHERE cc.object_id IS NOT NULL
)

SELECT * FROM enriched_context_integrations