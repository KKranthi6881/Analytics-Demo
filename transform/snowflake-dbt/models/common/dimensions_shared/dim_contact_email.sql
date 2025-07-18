{{ config(
    materialized="table",
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_contact_email','prep_contact_email')
]) }}

, dim_contact_email_prep AS (

    SELECT
        -- Surrogate Key 
        {{ dbt_utils.generate_surrogate_key(['email']) }} AS dim_contact_email_id,
        
        -- Natural key
        email,
        
        -- Descriptive attributes and Contact information
        domain_name,
        first_name,
        last_name,
        full_name,
        job_title,
        phone,
        account_name,
        
        -- Address attributes
        street,
        city,
        state,
        country,
        postal_code,
      
        -- Opt-out and preferences
        is_opted_out,
        is_gldc_opted_in,
        
        -- -- Flags and indicators
        is_zoominfo_enriched_sfdc,
        is_cognism_enriched_sfdc,
        
        -- Enrichment data
        zoominfo_contact_id_sfdc,
        zoominfo_contact_city_sfdc,
        zoominfo_contact_country_sfdc,
        zoominfo_contact_state_sfdc,
        zoominfo_mobile_phone_number_sfdc,
        zoominfo_phone_number_sfdc,
        cognism_city_sfdc,
        cognism_country_sfdc,
        cognism_state_sfdc,
        
        -- Source system presence flags 
        is_in_marketo,
        is_in_iterable,
        is_in_sfdc,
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
        
        -- Source system metadata
        source_system_array,
        
        -- Foreign Keys to join to source models for additional attributes
        iterable_user_fivetran_id,
        commonroom_id,
        dim_user_id,
        zuora_account_id,
        customer_dot_person_id,
        zendesk_person_id,
        zendesk_company_id,
        qualtrics_person_id,
        levelup_person_id,
        
        -- Audit fields
        created_date,
        CURRENT_TIMESTAMP AS dbt_created_at,
        CURRENT_TIMESTAMP AS dbt_updated_at

    FROM prep_contact_email

),

final AS (

    SELECT
        dim_contact_email_id,
        email,
        domain_name,
        first_name,
        last_name,
        full_name,
        job_title,
        phone,
        street,
        city,
        state,
        country,
        postal_code,
        account_name,
        is_opted_out,
        is_gldc_opted_in,
        is_zoominfo_enriched_sfdc,
        is_cognism_enriched_sfdc,
        zoominfo_contact_id_sfdc,
        zoominfo_contact_city_sfdc,
        zoominfo_contact_country_sfdc,
        zoominfo_contact_state_sfdc,
        zoominfo_mobile_phone_number_sfdc,
        zoominfo_phone_number_sfdc,
        cognism_city_sfdc,
        cognism_country_sfdc,
        cognism_state_sfdc,
        is_in_marketo,
        is_in_iterable,
        is_in_sfdc,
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
        source_system_array,
        iterable_user_fivetran_id,
        commonroom_id,
        dim_user_id,
        zuora_account_id,
        customer_dot_person_id,
        zendesk_person_id,
        zendesk_company_id,
        qualtrics_person_id,
        levelup_person_id,
        created_date,
        dbt_created_at,
        dbt_updated_at

    FROM dim_contact_email_prep

)

SELECT * FROM final
