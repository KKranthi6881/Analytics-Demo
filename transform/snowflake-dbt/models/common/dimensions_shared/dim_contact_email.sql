"""
Sample query, will update
"""
{{ config(
    materialized="table"
) }}

WITH prep_contact AS (
    SELECT * FROM {{ ref('prep_contact_email') }}
)

SELECT
    -- Surrogate Key (Required for dimensions)
    {{ dbt_utils.generate_surrogate_key(['email']) }} AS dim_contact_email_id,
    
    -- Natural Key
    email,
    
    -- Descriptive attributes following your current structure
    domain_name,
    job_title,
    first_name,
    last_name,
    full_name,
    created_date,
    
    -- Address attributes (grouped logically per style guide)
    street,
    city,
    state,
    country,
    postal_code,
    
    -- Contact information
    phone,
    account_name,
    
    -- Flags and indicators
    is_opted_out,
    is_gldc_opted_in,
    
    -- Source system flags (following naming conventions)
    is_in_sfdc,
    is_in_marketo,
    is_in_iterable,
    is_in_commonroom,
    is_in_gitlabdotcom,
    is_in_zuora,
    is_in_customerdot,
    is_in_zendesk,
    is_in_qualtrics,
    is_in_gainsight,
    is_in_levelup,
    is_in_rally,
    is_in_mailgun,
    
    -- Enrichment flags
    is_zoominfo_enriched_sfdc,
    is_cognism_enriched_sfdc,
    
    -- Source metadata
    source_system_array,
    
    -- Standard dimension metadata
    CURRENT_TIMESTAMP AS dbt_created_at,
    CURRENT_TIMESTAMP AS dbt_updated_at

FROM prep_contact