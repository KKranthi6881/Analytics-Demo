{{ config(
    materialized="table"
) }}

{{ simple_cte([
    ('marketo_lead_source','marketo_lead_source'),
    ('iterable_user_history_source','iterable_user_history_source'), 
    ('sfdc_contact_source','sfdc_contact_source'),
    ('sfdc_lead_source','sfdc_lead_source'), 
    ('commonroom_community_members_source','commonroom_community_members_source'), 
    ('gitlab_dotcom_users_source','gitlab_dotcom_users_source'), 
    ('gitlab_dotcom_user_details_source','gitlab_dotcom_user_details_source'),
    ('zuora_contact_source','zuora_contact_source'), 
    ('customers_db_customers_source','customers_db_customers_source'), 
    ('zendesk_users_source','zendesk_users_source'), 
    ('qualtrics_mailing_contacts','qualtrics_mailing_contacts'), 
    ('email_log_v2','email_log_v2'),
    ('company_person','company_person'),
    ('rally_marketing_list','rally_marketing_list'),
    ('level_up_users_source','level_up_users_source'),
    ('prep_crm_account','prep_crm_account')
]) }}


, marketo_person AS (

    SELECT
        'Marketo' AS source_system,
        marketo_lead_id AS dim_marketo_person_id,
        email,
        job_title,
        account_id_18_c AS dim_crm_account_id,
        company_name AS account_name,
        first_name AS marketo_first_name,
        last_name AS marketo_last_name,
        is_opt_in,
        opt_in_date,
        opt_out_date,
        CASE
            WHEN opt_out_date IS NOT NULL
                AND (opt_out_date >= opt_in_date
                    OR opt_in_date IS NULL)
            THEN TRUE
            ELSE FALSE
        END AS is_opted_out,
        phone,
        address AS street,
        state,
        country,
        postal_code,
        city,
        COALESCE(is_contact_inactive,is_lead_inactive) AS is_marketo_person_inactive,
        created_at::DATE AS created_date
    FROM marketo_lead_source
    WHERE email IS NOT NULL 
      AND created_at IS NOT NULL

), iterable_person AS (

    SELECT
        'Iterable' AS source_system,
        iterable_user_first_name AS iterable_first_name,
        iterable_user_last_name AS iterable_last_name,
        iterable_user_phone_number AS phone,
        iterable_user_signup_date AS created_date,
        iterable_user_fivetran_id AS iterable_user_fivetran_id,
        iterable_user_email AS email
    FROM iterable_user_history_source
    WHERE iterable_user_email IS NOT NULL 

), crm_person AS (

    SELECT
        'SFDC' AS source_system,
        contact_id AS sfdc_record_id,
        contact_email AS email,
        account_id AS dim_crm_account_id,
        CASE 
          WHEN zoominfo_company_id IS NOT NULL
            THEN TRUE
            ELSE FALSE
        END AS is_zoominfo_enriched,
        CASE 
          WHEN cognism_employee_count IS NOT NULL
            THEN TRUE
            ELSE FALSE
        END AS is_cognism_enriched,
        contact_first_name AS crm_first_name,
        contact_last_name AS crm_last_name,
        contact_status AS person_status,
        created_date,
        mailing_city AS city,
        mailing_country AS country,
        mailing_zip_code AS postal_code,
        mailing_state AS state,
        mailing_address AS street,
        mobile_phone AS phone,
        contact_title AS job_title,
        has_opted_out_email AS is_opted_out
    FROM sfdc_contact_source
    WHERE is_deleted = FALSE
      AND contact_email IS NOT NULL 
    
    UNION ALL
    
    SELECT
        'SFDC' AS source_system,
        lead_id AS sfdc_record_id,
        lead_email AS email,
        lean_data_matched_account AS dim_crm_account_id,
        CASE 
          WHEN zoominfo_company_id IS NOT NULL
            THEN TRUE
            ELSE FALSE
        END AS is_zoominfo_enriched,
        CASE 
          WHEN cognism_country IS NOT NULL
            THEN TRUE
            ELSE FALSE
        END AS is_cognism_enriched,
        lead_first_name AS crm_first_name,
        lead_last_name AS crm_last_name,
        lead_status AS person_status,
        created_date,
        city,
        country,
        postal_code AS postal_code,
        state,
        street,
        zoominfo_phone_number AS phone,
        title AS job_title,
        has_opted_out_email AS is_opted_out
    FROM sfdc_lead_source
    WHERE is_deleted = FALSE
        AND is_converted = FALSE
        AND lead_email IS NOT NULL 

), commonroom_person AS (

    SELECT
        'CommonRoom' AS source_system,
        primary_key AS commonroom_id,
        primary_email AS email,
        job_title,
        full_name,
        first_activity_date AS created_date,
        organization_name AS account_name
    FROM commonroom_community_members_source
    WHERE primary_email IS NOT NULL 

), gitlab_dotcom_person AS (

    SELECT 
       'Gitlab.com' AS source_system,
        email,
        gitlab_dotcom_users_source.user_id                                          AS dim_user_id,
        SPLIT_PART(users_name, ' ', 1)                                              AS first_name,
        SPLIT_PART(users_name, ' ', 2)                                              AS last_name,
        user_name                                                                   AS full_name,
        organization                                                                AS company_name,
        gitlab_dotcom_users_source.role                                             AS job_title,
        created_at::DATE                                                            AS created_date,
        gitlab_dotcom_user_details_source.initial_email_opt_in_value                AS is_opted_in
    FROM gitlab_dotcom_users_source
    LEFT JOIN gitlab_dotcom_user_details_source
        ON gitlab_dotcom_users_source.user_id=gitlab_dotcom_user_details_source.user_id
    WHERE email IS NOT NULL
    AND email != ''
    AND state = 'active'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY email ORDER BY created_date DESC)=1

), zuora_person AS (

    SELECT 
        'Zuora' AS source_system,
        contact_id AS zuora_contact_id,
        account_id AS zuora_account_id,
        work_email AS email,
        work_phone AS phone,
        first_name AS zuora_first_name,
        last_name AS zuora_last_name,
        created_date,
        street_address AS street,
        city,
        country,
        state,
        postal_code
    FROM zuora_contact_source
    WHERE work_email IS NOT NULL 

), customer_dot_person AS (

    SELECT
        'CustomersDot' AS source_system,
        customer_first_name,
        company,
        customer_id AS customer_dot_person_id,
        country,
        customer_created_at::DATE AS created_date,
        state,
        city,
        sfdc_account_id AS dim_crm_account_id,
        customer_phone_number AS phone,
        customer_last_name,
        customer_email AS email
    FROM customers_db_customers_source
    WHERE customer_email IS NOT NULL

), zendesk_person AS (

    SELECT
        'Zendesk' AS source_system,
        email,
        created_at::DATE AS created_date,
        user_id AS zendesk_person_id,
        name,
        phone
    FROM zendesk_users_source
    WHERE email IS NOT NULL

), qualtrics_person AS (

    SELECT
        'Qualtrics' AS source_system,
        contact_id AS qualtrics_person_id,
        contact_email AS email,
        contact_first_name AS qualtrics_first_name,
        contact_last_name AS qualtrics_last_name,
        contact_phone AS phone,
        is_unsubscribed
    FROM qualtrics_mailing_contacts
    WHERE contact_email IS NOT NULL

), gainsight_person AS (

    SELECT
        'Gainsight' AS source_system,
        email_log_v2.gs_person_id AS gainsight_person_id,
        email_log_v2.created_date,
        email_log_v2.name,
        email_log_v2.email_id AS email,
        company_person.email_opt_out_gc AS is_opted_out,
        company_person.sfdc_account_id AS dim_crm_account_id,
        company_person.title,
        company_person.gsid AS gainsight_company_id
    FROM email_log_v2
    LEFT JOIN company_person
      ON email_log_v2.gs_company_person_id=company_person.person_id
    WHERE email_log_v2.email_id IS NOT NULL

), level_up_person AS (

    SELECT 
        'LevelUp' AS source_system,
        country,
        created_at::DATE AS created_date,
        first_name AS level_up_first_name,
        user_id AS levelup_person_id,
        last_name AS level_up_last_name,
        ref4_user_company AS company,
        state,
        zip_code AS postal_code,
        username AS email
    FROM level_up_users_source
    WHERE username IS NOT NULL

), rally_person AS (

    SELECT
      'Rally' AS source_system,
      email_address AS email,
      job_title,
      is_opted_out
    FROM rally_marketing_list 
    
), email_unioned_base AS (

    SELECT DISTINCT
        email,
        source_system,
        1 AS source_rank
    FROM marketo_person
   
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        2 AS source_rank
    FROM iterable_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        3 AS source_rank
    FROM crm_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        4 AS source_rank
    FROM commonroom_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        5 AS source_rank
    FROM gitlab_dotcom_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        6 AS source_rank
    FROM zuora_person
   
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        7 AS source_rank
    FROM customer_dot_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        8 AS source_rank
    FROM zendesk_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        9 AS source_rank
    FROM qualtrics_person
    
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        10 AS source_rank
    FROM gainsight_person
   
    UNION ALL
    
    SELECT DISTINCT
        email,
        source_system,
        11 AS source_rank
    FROM level_up_person
    
    UNION ALL
    
    SELECT
      email,
      source_system,
      12 AS source_rank
    FROM rally_person

), email_unioned AS (

    SELECT DISTINCT
        email,
        REGEXP_REPLACE(SPLIT_PART(email, '@', 2) , '\.[^.]*$', '') as domain_name,
        LISTAGG(source_system, ', ')
     WITHIN GROUP (ORDER BY source_rank ASC) AS source_system_array
    FROM email_unioned_base
    GROUP BY 1,2
    
), coalesce_stage AS (

    SELECT DISTINCT
        {{ dbt_utils.generate_surrogate_key(['email_unioned.email']) }}                                AS dim_marketing_contact_id,
        email_unioned.email,
        email_unioned.domain_name,
        COALESCE(
          crm_person.job_title,
          marketo_person.job_title,
          commonroom_person.job_title,
          gitlab_dotcom_person.job_title,
          gainsight_person.title,
          rally_person.job_title
      ) AS job_title,
      
        COALESCE(
          crm_person.crm_first_name,
          marketo_person.marketo_first_name,
          iterable_person.iterable_first_name,
          gitlab_dotcom_person.first_name,
          zuora_person.zuora_first_name,
          customer_dot_person.customer_first_name,
          level_up_person.level_up_first_name,
          qualtrics_person.qualtrics_first_name
      ) AS first_name,

        COALESCE(
          crm_person.crm_last_name,
          marketo_person.marketo_last_name,
          iterable_person.iterable_last_name,
          gitlab_dotcom_person.last_name,
          zuora_person.zuora_last_name,
          customer_dot_person.customer_last_name,
          level_up_person.level_up_last_name,
          qualtrics_person.qualtrics_last_name
      ) AS last_name,

        COALESCE(
          gitlab_dotcom_person.full_name,
          zendesk_person.name,
          gainsight_person.name
      ) AS full_name_prep,

        COALESCE(
          full_name_prep,
          CONCAT(first_name, ' ', last_name)
      ) AS full_name,

        COALESCE(
          crm_person.dim_crm_account_id,
          marketo_person.dim_crm_account_id,
          customer_dot_person.dim_crm_account_id,
          gainsight_person.dim_crm_account_id
      ) AS dim_crm_account_id,

        COALESCE(
          crm_person.created_date,
          marketo_person.created_date,
          iterable_person.created_date,
          commonroom_person.created_date,
          gitlab_dotcom_person.created_date,
          zuora_person.created_date,
          customer_dot_person.created_date,
          zendesk_person.created_date,
          gainsight_person.created_date,
          level_up_person.created_date
      ) AS created_date,

        COALESCE(
          crm_person.street,
          marketo_person.street,
          zuora_person.street
      ) AS street,

        COALESCE(
          crm_person.city,
          marketo_person.city,
          zuora_person.city,
          customer_dot_person.city
      ) AS city,

        COALESCE(
          crm_person.state,
          marketo_person.state,
          zuora_person.state,
          customer_dot_person.state,
          level_up_person.state
      ) AS state,

        COALESCE(
          crm_person.country,
          marketo_person.country,
          zuora_person.country,
          customer_dot_person.country,
          level_up_person.country
      ) AS country,

        COALESCE(
          crm_person.postal_code,
          marketo_person.postal_code,
          zuora_person.postal_code,
          level_up_person.postal_code
      ) AS postal_code,

        COALESCE(
          prep_crm_account.crm_account_name,
          marketo_person.account_name,
          commonroom_person.account_name,
          customer_dot_person.company,
          level_up_person.company
      ) AS account_name,

        COALESCE(
          crm_person.phone,
          marketo_person.phone,
          iterable_person.phone,
          zuora_person.phone,
          customer_dot_person.phone,
          zendesk_person.phone,
          qualtrics_person.phone
      ) AS phone,

        COALESCE(
          crm_person.is_opted_out,
          marketo_person.is_opted_out,
          gainsight_person.is_opted_out,
          rally_person.is_opted_out
      ) AS is_opted_out,

        gitlab_dotcom_person.is_opted_in AS is_gldc_opted_in,
        crm_person.sfdc_record_id,
        IFF(crm_person.email IS NOT NULL, TRUE, FALSE) AS is_in_sfdc,
        crm_person.is_zoominfo_enriched,
        crm_person.is_cognism_enriched,
        marketo_person.dim_marketo_person_id,
        IFF(marketo_person.email IS NOT NULL, TRUE, FALSE) AS is_in_marketo,
        marketo_person.is_marketo_person_inactive,
        iterable_person.iterable_user_fivetran_id,
        IFF(iterable_person.email IS NOT NULL, TRUE, FALSE) AS is_in_iterable,
        commonroom_person.commonroom_id,
        IFF(commonroom_person.email IS NOT NULL, TRUE, FALSE) AS is_in_commonroom,
        gitlab_dotcom_person.dim_user_id,
        IFF(gitlab_dotcom_person.email IS NOT NULL, TRUE, FALSE) AS is_in_gitlabdotcom,
        zuora_person.zuora_contact_id,
        IFF(zuora_person.email IS NOT NULL, TRUE, FALSE) AS is_in_zuora,
        customer_dot_person.customer_dot_person_id,
        IFF(customer_dot_person.email IS NOT NULL, TRUE, FALSE) AS is_in_customerdot,
        zendesk_person.zendesk_person_id,
        IFF(zendesk_person.email IS NOT NULL, TRUE, FALSE) AS is_in_zendesk,
        qualtrics_person.qualtrics_person_id,
        IFF(qualtrics_person.email IS NOT NULL, TRUE, FALSE) AS is_in_qualtrics,
        gainsight_person.gainsight_person_id,
        gainsight_person.gainsight_company_id,
        IFF(gainsight_person.email IS NOT NULL, TRUE, FALSE) AS is_in_gainsight,
        level_up_person.levelup_person_id,
        IFF(level_up_person.email IS NOT NULL, TRUE, FALSE) AS is_in_levelup,
        IFF(rally_person.email IS NOT NULL, TRUE, FALSE) AS is_in_rally,
        email_unioned.source_system_array
    FROM email_unioned
    LEFT JOIN marketo_person
        ON email_unioned.email=marketo_person.email
    LEFT JOIN iterable_person
        ON email_unioned.email=iterable_person.email
    LEFT JOIN crm_person
        ON email_unioned.email=crm_person.email
    LEFT JOIN commonroom_person
        ON email_unioned.email=commonroom_person.email
    LEFT JOIN gitlab_dotcom_person
        ON email_unioned.email=gitlab_dotcom_person.email
    LEFT JOIN zuora_person 
        ON email_unioned.email=zuora_person .email
    LEFT JOIN customer_dot_person
        ON email_unioned.email=customer_dot_person.email
    LEFT JOIN zendesk_person
        ON email_unioned.email=zendesk_person.email
    LEFT JOIN qualtrics_person
        ON email_unioned.email=qualtrics_person.email
    LEFT JOIN gainsight_person
        ON email_unioned.email=gainsight_person.email
    LEFT JOIN level_up_person
        ON email_unioned.email=level_up_person.email
    LEFT JOIN rally_person
        ON email_unioned.email=rally_person.email
    LEFT JOIN prep_crm_account
        ON crm_person.dim_crm_account_id=prep_crm_account.dim_crm_account_id
    {{dbt_utils.group_by(n=40)}}

),

final AS (
SELECT * EXCLUDE(full_name),
IFF(full_name IS NULL and first_name IS NOT NULL,CONCAT(first_name,' ',last_name),full_name) AS full_name
FROM coalesce_stage)

SELECT * 
FROM final

