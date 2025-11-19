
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
    conversation_contexts.object_id,
    conversation_contexts.object_type AS name,
    
    -- Additional enriched fields from Gong Data Cloud
    calls.conversation_key,
    conversation_contexts.fields_snapshot,
    conversation_contexts.mapped_fields_snapshot,
    conversation_contexts.conversation_context_real_run_at,
    
    -- Integration system information
    CASE 
      WHEN conversation_contexts.object_type ILIKE '%salesforce%' THEN 'Salesforce'
      WHEN conversation_contexts.object_type ILIKE '%hubspot%' THEN 'HubSpot'
      WHEN conversation_contexts.object_type ILIKE '%crm%' THEN 'CRM'
      ELSE 'Unknown'
    END AS integration_system,
    
    -- Extract specific field information from snapshots
    conversation_contexts.fields_snapshot:account_name::VARCHAR AS account_name,
    conversation_contexts.fields_snapshot:opportunity_name::VARCHAR AS opportunity_name,
    conversation_contexts.fields_snapshot:contact_name::VARCHAR AS contact_name,
    conversation_contexts.mapped_fields_snapshot:deal_stage::VARCHAR AS deal_stage,
    conversation_contexts.mapped_fields_snapshot:deal_amount::NUMBER AS deal_amount,
    
    -- Timing information
    conversation_contexts.conversation_context_real_run_at AS timing,
    
    -- Systems array (reconstructed)
    ARRAY_CONSTRUCT(conversation_contexts.object_type) AS systems,
    
    -- Metadata
    conversation_contexts.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM calls
  INNER JOIN conversation_contexts 
    ON calls.conversation_key = conversation_contexts.conversation_key
  WHERE conversation_contexts.object_id IS NOT NULL
)

SELECT * FROM enriched_context_integrations