WITH source AS (

  SELECT *
  FROM {{ source('salesforce', 'case') }}

),

renamed AS (
  SELECT
    id AS case_id,
    account_owner__c AS account_owner,
    accountid AS account_id,
    businesshoursid AS business_hours_id,
    casenumber AS case_number,
    closeddate AS closed_date,
    contactemail AS contact_email,
    contactfax AS contact_fax,
    contactid AS contact_id,
    contactmobile AS contact_mobile,
    contactphone AS contact_phone,
    description,
    from_chatter_feed_id__c AS from_chatter_feed_id,
    isclosed AS is_closed,
    isclosedoncreate AS is_closed_on_create,
    isescalated AS is_escalated,
    origin,
    ownerid AS owner_id,
    priority,
    case_reason__c AS reason,
    recordtypeid AS record_type_id,
    resolution_action__c AS resolution_action,
    sourceid AS source_id,
    status,
    subject,
    suppliedcompany AS supplied_company,
    suppliedemail AS supplied_email,
    suppliedname AS supplied_name,
    suppliedphone AS supplied_phone,
    type AS case_type,
    opportunity__c AS opportunity_id,
    Close_Case_Spam__c AS spam_checkbox, 
    context__c AS context,
    feedback__c AS feedback,
    feedback_type__c AS feedback_type,
    Date_Time_First_Responded__c AS first_responded_date,
    Time_to_First_Response__c AS time_to_first_response, 
    Notes__c AS next_steps,
    Next_Steps_Date__c AS next_steps_date,
    next_steps_history__c AS next_steps_history,
    dr_deal_id__c AS dr_deal_id,
    primary_registration__c AS primary_deal_registration,
    case_close_reason__c AS case_close_reason,
    first_case_owner__c AS first_case_owner_name,
    days_since_last_activity__c AS days_since_last_activity,
    -- add columns for product insight 
    account_demographics_area__c                AS account_demographics_area,
    account_demographics_region__c              AS account_demographics_region,
    account_demographics_role_type__c           AS account_demographics_role_type,
    account_demographics_upa_country__c         AS account_demographics_upa_country,
    case_age__c                                 AS case_age_in_days,
    competitor__c                               AS competitor,
    current_hosting_environment__c              AS current_hosting_environment,
    customer_collaboration_project__c           AS customer_collaboration_project,
    customer_meeting_notes__c                   AS customer_meeting_notes,
    escalation_exit_criteria__c                 AS escalation_exit_criteria,
    general_description_additional_context__c   AS general_description_additional_context,
    predicted_risk_impact__c                    AS predicted_risk_impact,
    product_dri__c                              AS product_dri,
    severity__c                                 AS severity,
    what_is_the_use_case__c                     AS primary_use_case,
    who_needs_to_be_involved__c                 AS who_needs_to_be_involved,
    -- metadata
    createdbyid AS created_by_id,
    createddate AS created_date,
    isdeleted AS is_deleted,
    lastmodifiedbyid AS last_modified_by_id,
    lastmodifieddate AS last_modified_date,
    systemmodstamp,
    CONVERT_TIMEZONE(
      'America/Los_Angeles', CURRENT_TIMESTAMP()
    ) AS _last_dbt_run,

  FROM source

)

SELECT *
FROM renamed
