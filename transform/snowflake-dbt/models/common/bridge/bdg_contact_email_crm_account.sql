{{ config(
    materialized="table",
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_contact_email','prep_contact_email'),
    ('sfdc_contact_source','sfdc_contact_source'),
    ('sfdc_lead_source','sfdc_lead_source')
]) }}

-- Get standardized emails from prep_contact_email for SFDC records
, prep_emails AS (

    SELECT DISTINCT
        email,
        source_system_array
    FROM prep_contact_email
    WHERE is_in_sfdc = TRUE
      AND email IS NOT NULL

)

, sfdc_accounts AS (
-- Get SFDC Contact account relationships
    SELECT DISTINCT
        contact_email AS email,
        contact_id AS sfdc_record_id,
        account_id AS dim_crm_account_id
    FROM sfdc_contact_source
    WHERE is_deleted = FALSE
      AND contact_email IS NOT NULL
      AND account_id IS NOT NULL

    UNION ALL
    
-- Get SFDC Lead account relationships
    SELECT DISTINCT
        lead_email AS email,
        lead_id AS sfdc_record_id,
        lean_data_matched_account AS dim_crm_account_id
    FROM sfdc_lead_source
    WHERE is_deleted = FALSE
      AND is_converted = FALSE
      AND lead_email IS NOT NULL
      AND lean_data_matched_account IS NOT NULL

)

-- Join prep emails with SFDC account relationships
, email_account_relationships AS (

  SELECT 
  prep_emails.email,
  sfdc_accounts.dim_crm_account_id,
  sfdc_accounts.sfdc_record_id,
  CURRENT_TIMESTAMP AS dbt_created_at,
  CURRENT_TIMESTAMP AS dbt_updated_at
  FROM prep_emails
  LEFT JOIN sfdc_accounts
  ON prep_emails.email = sfdc_accounts.email

),

-- Generate surrogate keys and final structure
final AS (

    SELECT
        -- Bridge table surrogate key
        {{ dbt_utils.generate_surrogate_key(['email', 'dim_crm_account_id','sfdc_record_id']) }} AS bdg_contact_email_crm_account_id,
        
        -- Foreign keys to dimension tables
        {{ dbt_utils.generate_surrogate_key(['email']) }} AS dim_contact_email_id,
        
        
        -- Key fields
        email,
        dim_crm_account_id,
        sfdc_record_id,
        
        -- Bridge table metadata
        dbt_created_at,
        dbt_updated_at
    FROM email_account_relationships

)

SELECT * FROM final
