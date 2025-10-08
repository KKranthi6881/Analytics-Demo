{{ config(
    materialized='table'
) }}

{{ simple_cte([

    ('fct_campaign','fct_campaign'),
    ('dim_campaign','dim_campaign'),
    ('dim_crm_user','dim_crm_user'),
    ('dim_date', 'dim_date'),
    ('mart_crm_person','mart_crm_person'),
    ('mart_crm_opportunity','mart_crm_opportunity'),
    ('sfdc_campaign_member','sfdc_campaign_member_source'),
    ('map_person_territory','map_person_territory'),
    ('fct_sales_dev_lead_conversion','fct_sales_dev_lead_conversion'),
    ('sfdc_lead_snapshots_source','sfdc_lead_snapshots_source'),
    ('sfdc_contact_snapshots_source','sfdc_contact_snapshots_source'),
    ('sfdc_lead','sfdc_lead_source'),
    ('mart_crm_touchpoint','mart_crm_touchpoint')
  ]) 
}},

campaigns AS (
  SELECT
    dim_campaign.dim_campaign_id,
    fct_campaign.dim_parent_campaign_id,
    dim_campaign.campaign_name,
    dim_campaign.status                                         AS campaign_status,
    dim_campaign.description                                    AS campaign_description,
    dim_campaign.budget_holder,
    dim_campaign.allocadia_id,
    dim_campaign.is_a_channel_partner_involved,
    dim_campaign.is_an_alliance_partner_involved,
    dim_campaign.is_this_an_in_person_event,
    dim_campaign.alliance_partner_name,
    dim_campaign.channel_partner_name,
    dim_campaign.total_planned_mqls,
    dim_campaign.will_there_be_mdf_funding,
    dim_campaign.campaign_partner_crm_id,
    dim_campaign.is_white_glove_campaign,
    dim_campaign.is_brand_request_campaign,
    dim_campaign.is_content_request_campaign,
    dim_campaign.is_field_cto_supported,
    dim_campaign.is_sa_supported,
    dim_campaign.is_customer_speaker_present,
    dim_campaign.type                                           AS campaign_type,
    fct_campaign.campaign_owner_id,
    campaign_owner.user_name                                    AS campaign_owner_name,
    campaign_owner.manager_name                                 AS campaign_owner_manager_name,
    fct_campaign.created_by_id                                  AS campaign_created_by_id,
    fct_campaign.start_date                                     AS campaign_start_date,
    COALESCE(TRY_TO_DATE(LEFT(dim_campaign.campaign_name, 8), 'YYYYMMDD'), campaign_start_date) AS true_event_date,
    fct_campaign.end_date                                       AS campaign_end_date,
    fct_campaign.created_date                                   AS campaign_created_date,
    fct_campaign.region                                         AS campaign_region,
    fct_campaign.sub_region                                     AS campaign_sub_region,
    fct_campaign.budgeted_cost                                  AS campaign_budgeted_cost,
    fct_campaign.actual_cost                                    AS campaign_actual_cost,
    fct_campaign.expected_response                              AS campaign_expected_response,
    fct_campaign.expected_revenue                               AS campaign_expected_revenue,
    fct_campaign.amount_all_opportunities,
    fct_campaign.amount_won_opportunities,
    fct_campaign.count_contacts,
    fct_campaign.count_converted_leads,
    fct_campaign.count_leads,
    fct_campaign.count_opportunities,
    fct_campaign.count_responses,
    fct_campaign.count_won_opportunities,
    dim_campaign.series_campaign_id,
    dim_campaign.series_campaign_name,
    IFF(true_event_date > CURRENT_DATE, TRUE, FALSE) AS future_event_flag,

    -- dates
    campaign_start.fiscal_quarter_name_fy                       AS campaign_fiscal_quarter_name_fy,
    campaign_start.fiscal_year                                  AS campaign_fiscal_year

  FROM
    fct_campaign
  LEFT JOIN dim_campaign
    ON fct_campaign.dim_campaign_id = dim_campaign.dim_campaign_id
  LEFT JOIN dim_crm_user AS campaign_owner
    ON fct_campaign.campaign_owner_id = campaign_owner.dim_crm_user_id
  INNER JOIN dim_date AS campaign_start
    ON fct_campaign.start_date_id = campaign_start.date_id

  WHERE true_event_date >= '2023-02-01'
    AND campaign_type IN ('Owned Event', 'Workshop', 'Executive Roundtables', 'Webcast', 
                            'Sponsored Webcast', 'Conference', 'Speaking Session', 'Virtual Sponsorship',
                            'Self-Service Virtual Event', 'Vendor Arranged Meetings', 'Live Event')
    AND campaign_status IN ('In Progress', 'Planned', 'Completed')

),

snapshot_dates AS (
  SELECT 
    dim_campaign_id,
    DATEADD(DAY, -2, CURRENT_DATE)                              AS date_day,
    'Current Date'                                              AS event_snapshot_type
  FROM 
    campaigns

  UNION

  SELECT 
    dim_campaign_id,
    true_event_date                                             AS date_day,
    'Event Date'                                                AS event_snapshot_type
  FROM 
    campaigns

  UNION

  SELECT 
    dim_campaign_id,
    DATEADD(DAY, 14, true_event_date)                           AS date_day,
    '14 Days Post Event'                                        AS event_snapshot_type
  FROM 
    campaigns

  UNION

  SELECT 
    dim_campaign_id,
    DATEADD(DAY, 30, true_event_date)                           AS date_day,
    '30 Days Post Event'                                        AS event_snapshot_type
  FROM 
    campaigns

  UNION

  SELECT 
    dim_campaign_id,
    DATEADD(DAY, 90, true_event_date)                           AS date_day,
    '90 Days Post Event'                                        AS event_snapshot_type
  FROM 
    campaigns
),

linear_mqls AS (
  SELECT 
    dim_campaign_id,
    dim_crm_person_id,
    sfdc_record_id,
    SUM(pre_mql_weight)                                         AS pre_mql_weight
  FROM 
    mart_crm_touchpoint
  GROUP BY ALL
),

campaign_member_prep AS (
  SELECT 
    sfdc_campaign_member.campaign_id                            AS dim_campaign_id,
    sfdc_campaign_member.lead_or_contact_id                     AS sfdc_record_id,
    sfdc_campaign_member.campaign_member_has_responded,
    sfdc_campaign_member.campaign_member_response_date,
    sfdc_campaign_member.campaign_member_status,
    sfdc_campaign_member.campaign_member_created_date,
    IFNULL(sfdc_campaign_member.campaign_member_response_date,
    sfdc_campaign_member.campaign_member_created_date)          AS last_interaction_date,
    sfdc_campaign_member.utm_campaign,
    sfdc_campaign_member.utm_medium,
    sfdc_campaign_member.utm_source,
    sfdc_campaign_member.last_form_submission_page,
    campaigns.campaign_fiscal_quarter_name_fy,
    campaigns.campaign_type,
    campaigns.true_event_date,
    campaigns.campaign_name
  FROM 
    sfdc_campaign_member
  INNER JOIN campaigns 
    ON sfdc_campaign_member.campaign_id = campaigns.dim_campaign_id
  INNER JOIN snapshot_dates 
    ON sfdc_campaign_member.campaign_id = snapshot_dates.dim_campaign_id
  WHERE sfdc_campaign_member.is_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (
      PARTITION BY sfdc_campaign_member.lead_or_contact_id, sfdc_campaign_member.campaign_id
      ORDER BY sfdc_campaign_member.campaign_member_created_date DESC) = 1 -- There are duplicates in the campaign member table
),

campaign_members_snapshot_base AS (
  SELECT 
    campaign_member_prep.*,
    snapshot_dates.date_day                                     AS event_snapshot_date,
    snapshot_dates.event_snapshot_type
  FROM 
    campaign_member_prep
  INNER JOIN snapshot_dates
    ON campaign_member_prep.dim_campaign_id = snapshot_dates.dim_campaign_id
),

lead_status_snapshot_history AS (
  SELECT
    COALESCE(sfdc_lead.converted_contact_id, sfdc_lead_snapshots_source.lead_id) AS sfdc_record_id,
    sfdc_lead_snapshots_source.lead_status,
    dbt_valid_from,
    dbt_valid_to
  FROM sfdc_lead_snapshots_source
  INNER JOIN sfdc_lead 
    ON sfdc_lead_snapshots_source.lead_id = sfdc_lead.lead_id
  INNER JOIN campaign_member_prep
    ON COALESCE(sfdc_lead.converted_contact_id, sfdc_lead_snapshots_source.lead_id) = campaign_member_prep.sfdc_record_id
  WHERE sfdc_lead.is_deleted = FALSE

  UNION ALL

  SELECT
    sfdc_contact_snapshots_source.contact_id                    AS sfdc_record_id,
    contact_status                                              AS lead_status,
    dbt_valid_from,
    dbt_valid_to
  FROM
    sfdc_contact_snapshots_source
  INNER JOIN campaign_member_prep
    ON sfdc_contact_snapshots_source.contact_id = campaign_member_prep.sfdc_record_id
),

lead_status_daily AS (
  SELECT DISTINCT
    dim_date.date_day                                           AS snapshot_date,
    sfdc_record_id,
    LAST_VALUE(lead_status) OVER 
      (PARTITION BY sfdc_record_id, snapshot_date 
      ORDER BY snapshot_date)                                   AS lead_status_snapshot,
    FIRST_VALUE(lead_status) OVER 
      (PARTITION BY sfdc_record_id 
      ORDER BY snapshot_date)                                   AS initial_lead_status,
    FIRST_VALUE(snapshot_date) OVER 
      (PARTITION BY sfdc_record_id 
      ORDER BY snapshot_date)                                   AS initial_lead_status_date
  FROM
    dim_date
  INNER JOIN
    lead_status_snapshot_history
    ON date_day BETWEEN dbt_valid_from::DATE AND COALESCE(dbt_valid_to::DATE, CURRENT_DATE())
  WHERE date_day BETWEEN '2023-02-01' AND CURRENT_DATE - 1
),

sales_dev_activity AS (
  SELECT 
    dim_crm_person_id,
    MAX(last_sales_dev_activity_date)                           AS last_sales_dev_activity_date
  FROM 
    fct_sales_dev_lead_conversion
  GROUP BY ALL
),

final AS (
  SELECT 
    -- id's
    mart_crm_person.dim_crm_person_id,
    campaign_members_snapshot_base.dim_campaign_id,
    campaign_members_snapshot_base.sfdc_record_id,
    mart_crm_person.marketo_lead_id,
    {{ dbt_utils.generate_surrogate_key([
    'campaign_members_snapshot_base.dim_campaign_id',
    'map_person_territory.report_geo',
    'map_person_territory.report_region',
    'map_person_territory.report_area',
    'map_person_territory.report_sales_segment'
    ]) }}                                                         AS pseudo_account_id,
    IFNULL(mart_crm_person.dim_crm_account_id, pseudo_account_id) AS person_account_id,
    -- Campaign
    campaign_members_snapshot_base.true_event_date,
    campaign_members_snapshot_base.event_snapshot_type,
    campaign_members_snapshot_base.event_snapshot_date,
    campaign_members_snapshot_base.campaign_name,
    campaign_members_snapshot_base.campaign_fiscal_quarter_name_fy,
    campaign_members_snapshot_base.campaign_type,
    -- member
    campaign_members_snapshot_base.campaign_member_has_responded,
    campaign_members_snapshot_base.campaign_member_response_date,
    campaign_members_snapshot_base.campaign_member_status,
    campaign_members_snapshot_base.campaign_member_created_date,
    campaign_members_snapshot_base.last_interaction_date,
    campaign_members_snapshot_base.utm_campaign,
    campaign_members_snapshot_base.utm_medium,
    campaign_members_snapshot_base.utm_source,
    campaign_members_snapshot_base.last_form_submission_page,
    -- person
    mart_crm_person.report_geo                                  AS report_person_geo,
    mart_crm_person.report_region                               AS report_person_region,
    mart_crm_person.report_area                                 AS report_person_area,
    mart_crm_person.report_sales_segment                        AS report_person_segment,
    mart_crm_person.dim_crm_user_id                             AS person_owner_id,
    person_owner.user_name                                      AS person_owner_user_name,
    person_owner.user_role_name                                 AS person_owner_user_role_name,
    person_owner.department                                     AS person_owner_department,
    person_owner.manager_name                                   AS person_owner_manager_name,
    mart_crm_person.mql_date_first_pt,
    mart_crm_person.mql_date_latest_pt,
    mart_crm_person.created_date                                AS person_created_date,
    mart_crm_person.inquiry_date_pt,
    mart_crm_person.accepted_date                               AS person_accepted_date,
    mart_crm_person.email_domain_type,
    mart_crm_person.status                                      AS person_status,
    mart_crm_person.lead_source,
    mart_crm_person.source_buckets,
    sales_dev_activity.last_sales_dev_activity_date,
    IFF(
        sales_dev_activity.last_sales_dev_activity_date >= campaign_members_snapshot_base.campaign_member_created_date,
        TRUE, FALSE
    )                                                           AS is_sales_dev_worked_lead,
    mart_crm_person.is_mql,
    mart_crm_person.is_inquiry,
    mart_crm_person.is_high_priority,
    mart_crm_person.high_priority_datetime,
    mart_crm_person.bizible_mql_ad_campaign_name,
    mart_crm_person.bizible_mql_marketing_channel,
    mart_crm_person.is_first_order_person,
    CASE 
      WHEN mart_crm_person.persona_category IS NULL  
        THEN 'UNKNOWN'
      WHEN mart_crm_person.persona_category = 'Not Enough Info' 
        THEN 'UNKNOWN'
      ELSE mart_crm_person.persona_category
    END                                                         AS persona_category,
    mart_crm_person.status                                      AS lead_status_live,
    IFNULL(event_lead_status.lead_status_snapshot,
           'Inquiry')                                           AS lead_status_event,
    IFNULL(snapshot_status.lead_status_snapshot,
           'Inquiry')                                           AS lead_status_snapshot,
    IFNULL(linear_mqls.pre_mql_weight,0)                        AS pre_mql_weight,
    IFF(
        mql_date_first_pt 
          BETWEEN campaign_member_created_date 
          AND campaign_members_snapshot_base.event_snapshot_date,
        pre_mql_weight,0
        )                                                       AS pre_mql_weight_snapshot,
    IFF(
        mart_crm_person.mql_date_first_pt 
          BETWEEN campaign_members_snapshot_base.campaign_member_created_date 
          AND campaign_members_snapshot_base.event_snapshot_date,
        TRUE, FALSE 
        )                                                       AS is_mql_snapshot,
    IFF(
        mart_crm_person.mql_date_latest_pt 
          BETWEEN campaign_member_created_date 
          AND campaign_members_snapshot_base.event_snapshot_date,
        TRUE, FALSE 
        )                                                       AS is_re_mql_snapshot,
    IFF(
        mart_crm_person.high_priority_datetime 
          BETWEEN campaign_member_created_date 
          AND campaign_members_snapshot_base.event_snapshot_date,
        TRUE, FALSE 
        )                                                       AS is_high_priority_snapshot,
    CASE
      WHEN campaign_member_has_responded
        AND (is_mql_snapshot = TRUE OR 
            is_re_mql_snapshot = TRUE OR 
            is_high_priority_snapshot = TRUE)
        AND campaign_members_snapshot_base.event_snapshot_date >= campaign_members_snapshot_base.last_interaction_date -- snapshot is after campaign association 
      THEN TRUE
      ELSE FALSE
    END                                                         AS is_follow_up_requested,
    CASE
      WHEN is_follow_up_requested = TRUE 
        AND IFNULL(event_lead_status.lead_status_snapshot, 'Inquiry') != IFNULL(snapshot_status.lead_status_snapshot, 'Inquiry')
      THEN TRUE
      WHEN is_follow_up_requested = TRUE 
        AND snapshot_status.lead_status_snapshot IN ('Qualifying','Qualified', 'Recycle') 
      THEN TRUE 
      ELSE FALSE
    END                                                         AS is_follow_up_completed,
    IFF(is_follow_up_requested = TRUE, 
        mart_crm_person.dim_crm_person_id, NULL)                AS follow_up_requested_person_id,
    IFF(is_follow_up_completed = TRUE,
        mart_crm_person.dim_crm_person_id, NULL)                AS follow_up_completed_person_id,
    IFF(campaign_members_snapshot_base.campaign_member_has_responded, 
        mart_crm_person.dim_crm_person_id, FALSE)               AS attended_person_id
  FROM campaign_members_snapshot_base
  LEFT JOIN mart_crm_person
    ON campaign_members_snapshot_base.sfdc_record_id = mart_crm_person.sfdc_record_id
  LEFT JOIN dim_crm_user person_owner 
    ON mart_crm_person.dim_crm_user_id = dim_crm_user.dim_crm_user_id
  LEFT JOIN lead_status_daily  snapshot_status
    ON campaign_members_snapshot_base.sfdc_record_id = snapshot_status.sfdc_record_id
    AND campaign_members_snapshot_base.event_snapshot_date = snapshot_status.snapshot_date
  LEFT JOIN lead_status_daily event_lead_status
    ON campaign_members_snapshot_base.sfdc_record_id = event_lead_status.sfdc_record_id
    AND campaign_members_snapshot_base.last_interaction_date = event_lead_status.snapshot_date
  LEFT JOIN map_person_territory
    ON mart_crm_person.dim_crm_person_id = map_person_territory.dim_crm_person_id
  LEFT JOIN linear_mqls
    ON campaign_members_snapshot_base.sfdc_record_id = linear_mqls.dim_crm_person_id
    AND campaign_members_snapshot_base.dim_campaign_id = linear_mqls.dim_campaign_id
  LEFT JOIN sales_dev_activity
    ON mart_crm_person.dim_crm_person_id = sales_dev_activity.dim_crm_person_id
  WHERE mart_crm_person.email_domain != 'gitlab.com'
)
SELECT *
FROM final

