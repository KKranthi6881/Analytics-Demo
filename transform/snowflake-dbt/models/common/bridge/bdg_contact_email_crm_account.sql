{{ config(
    materialized="table"
) }}

{{ simple_cte([
    ('marketo_lead_source','marketo_lead_source'),
    ('sfdc_contact_source','sfdc_contact_source'),
    ('sfdc_lead_source','sfdc_lead_source'), 
    ('customers_db_customers_source','customers_db_customers_source'), 
    ('email_log_v2','email_log_v2'),
    ('company_person','company_person')
]) }}

-- Get all email to CRM account relationships from each source system
, email_account_relationships AS (

    -- Marketo relationships (source_rank = 1)
    SELECT DISTINCT
        email,
        account_id_18_c AS dim_crm_account_id,
        'Marketo' AS source_system,
        1 AS source_rank
    FROM marketo_lead_source
    WHERE email IS NOT NULL 
      AND account_id_18_c IS NOT NULL
      AND created_at IS NOT NULL

    UNION ALL

    -- SFDC Contact relationships (source_rank = 3)
    SELECT DISTINCT
        contact_email AS email,
        account_id AS dim_crm_account_id,
        'SFDC' AS source_system,
        3 AS source_rank
    FROM sfdc_contact_source
    WHERE contact_email IS NOT NULL 
      AND account_id IS NOT NULL
      AND is_deleted = FALSE

    UNION ALL

    -- SFDC Lead relationships (source_rank = 3)
    SELECT DISTINCT
        lead_email AS email,
        lean_data_matched_account AS dim_crm_account_id,
        'SFDC' AS source_system,
        3 AS source_rank
    FROM sfdc_lead_source
    WHERE lead_email IS NOT NULL 
      AND lean_data_matched_account IS NOT NULL
      AND is_deleted = FALSE
      AND is_converted = FALSE

    UNION ALL

    -- Customers.gitlab.com relationships (source_rank = 7)
    SELECT DISTINCT
        customer_email AS email,
        sfdc_account_id AS dim_crm_account_id,
        'CustomersDot' AS source_system,
        7 AS source_rank
    FROM customers_db_customers_source
    WHERE customer_email IS NOT NULL
      AND sfdc_account_id IS NOT NULL

    UNION ALL

    -- Gainsight relationships (source_rank = 10)
    SELECT DISTINCT
        email_log_v2.email_id AS email,
        company_person.sfdc_account_id AS dim_crm_account_id,
        'Gainsight' AS source_system,
        10 AS source_rank
    FROM email_log_v2
    LEFT JOIN company_person
      ON email_log_v2.gs_company_person_id = company_person.person_id
    WHERE email_log_v2.email_id IS NOT NULL
      AND company_person.sfdc_account_id IS NOT NULL

),

-- Deduplicate and add metadata
bridge_prep AS (

    SELECT DISTINCT
        email,
        dim_crm_account_id,
        source_system,
        source_rank,
        CURRENT_TIMESTAMP AS dbt_created_at,
        CURRENT_TIMESTAMP AS dbt_updated_at
    FROM email_account_relationships

),

-- Generate surrogate keys and final structure
final AS (

    SELECT
        -- Bridge table surrogate key
        {{ dbt_utils.generate_surrogate_key(['email', 'dim_crm_account_id']) }} AS bdg_contact_email_crm_account_id,
        
        -- Foreign keys to dimension tables
        {{ dbt_utils.generate_surrogate_key(['email']) }} AS dim_contact_email_id,
        dim_crm_account_id,
        
        -- Natural keys for transparency
        email,
        
        -- Bridge metadata
        source_system,
        source_rank,
        
        -- Audit fields
        dbt_created_at,
        dbt_updated_at

    FROM bridge_prep

)

SELECT * FROM final