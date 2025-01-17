{{ config(
  materialized='table',
  tags=["mnpi_exception"]
  ) }}


WITH target_geos AS (
  -- This table is the target subset of the assigned user geo values in Salesforce
  SELECT *
  FROM (
    VALUES
    ('AMER'),
    ('EMEA'),
    ('APJ'),
    ('APAC'),
    ('JAPAN'),
    ('PUBSEC'),
    ('SMB'),
    ('CHANNEL')
  ) AS geos (target_geos)
),

target_user_roles AS (
  -- This table is a list of the user roles and PUBSEC access of those roles
  -- for those Salesforce users that do not have an assigned geo
  SELECT *
  FROM (
    VALUES
    ('CMO', TRUE),
    ('CRO', TRUE),
    ('Director - SA High Velocity', TRUE),
    ('XDR Operations Sr.Manager_ALL_ALL_ALL', TRUE),
    ('Director CSM', TRUE),
    ('Director of Professional Services', TRUE),
    ('Executive', TRUE),
    ('Field CTO', TRUE),
    ('Field Marketing Director', TRUE),
    ('Field Marketing Manager_Global', TRUE),
    ('Global CSE Director', TRUE),
    ('VP Sales Development', TRUE),
    ('VP PARTNERS', TRUE),
    ('VPSA', TRUE),
    ('RM_ALL', TRUE),
    ('Director XDR Operations ALL_ ALL_ ALL', TRUE),
    ('XDR Operations Senior Associate ALL_ ALL_ ALL', TRUE),
    ('Global XDREnablement Manager ALL ALL ALL', TRUE),
    ('Global SDR Manager', FALSE),
    ('RSD ENTG', TRUE),
    ('Executive - Global Minus Pubsec', FALSE),
    ('Implementation Engineers - Global (with/without Pubsec)', FALSE),
    ('Marketing Operations Manager', FALSE),
    ('Marketing Program Manager', FALSE),
    ('ABM Manager', FALSE)
  ) AS roles (target_roles, has_pubsec)
),

override_crm_users AS (
  -- This table is the list of crm users where it is needed to override the geo assignment and grant access to everything
  SELECT *
  FROM (
    VALUES
      ('0054M000004PAFYQA4')
    ) AS geos (crm_user_id)
),

override_pubsec_user_roles AS (
  -- This table is the list of crm user roles where it is needed to override the geo assignment and grant access to PubSec accounts
  SELECT *
  FROM (
    VALUES
      ('00E8X000001vcEQUAY'),
      ('00E8X000001vcEfUAI'),
      ('00E8X000001vcDXUAY')
    ) AS geos (crm_user_role_id)
),

pubsec_user_group AS (
  SELECT 
    DISTINCT 
    dim_crm_user.dim_crm_user_id

  FROM {{ ref('sfdc_group_member_source') }} AS sfdc_group_member_source
    LEFT JOIN {{ ref('sfdc_group_source') }} AS sfdc_group_source 
      ON sfdc_group_member_source.group_id = sfdc_group_source.group_id
    LEFT JOIN {{ ref('dim_crm_user') }} AS dim_crm_user 
      ON sfdc_group_member_source.user_or_group_id = dim_crm_user.dim_crm_user_id
WHERE sfdc_group_member_source.group_id IN (
'00G4M000002KxljUAC', -- SAFE 2.0 - Pub Sec Hierarchy Exceptions
'00G8X000006HAyVUAW' -- SAFE 2.0 - PUBSEC
)
),

sfdc_user_source AS (
  SELECT *
  FROM {{ ref('dim_crm_user') }}
),

tableau_group_source AS (
  SELECT *
  FROM {{ ref('tableau_cloud_groups_source') }}
),

sfdc_filtered AS (
  -- This CTE is for applying the user parameters that will later be used for application of geos.
  SELECT
    sfdc_user_source.dim_crm_user_id,
    sfdc_user_source.user_email,
    sfdc_user_source.crm_user_geo,
    sfdc_user_source.user_role_name,
    sfdc_user_source.user_role_id,
    IFF(target_geos.target_geos IS NOT NULL, TRUE, FALSE)        AS has_user_geo,
    IFF(target_user_roles.target_roles IS NOT NULL, TRUE, FALSE) AS has_global,
    IFF(
      target_user_roles.target_roles IS NOT NULL
      AND target_user_roles.has_pubsec = TRUE, TRUE, FALSE
    )                                                            AS has_pubsec,
    IFF(override_crm_users.crm_user_id IS NOT NULL, TRUE, FALSE) AS has_crm_user_override,
    IFF(override_pubsec_user_roles.crm_user_role_id IS NOT NULL, TRUE, FALSE) AS has_pubsec_user_role_override,
    IFF(pubsec_user_group.dim_crm_user_id IS NOT NULL, TRUE, FALSE) AS has_pubsec_user_group

  FROM sfdc_user_source
  LEFT JOIN target_geos
    ON LOWER(sfdc_user_source.crm_user_geo) = LOWER(target_geos.target_geos)
  LEFT JOIN target_user_roles
    ON LOWER(sfdc_user_source.user_role_name) = LOWER(target_user_roles.target_roles)
  LEFT JOIN override_crm_users
    ON sfdc_user_source.dim_crm_user_id = override_crm_users.crm_user_id
  LEFT JOIN override_pubsec_user_roles
    ON sfdc_user_source.user_role_id = override_pubsec_user_roles.crm_user_role_id
  LEFT JOIN pubsec_user_group
    ON sfdc_user_source.dim_crm_user_id = pubsec_user_group.dim_crm_user_id
  WHERE sfdc_user_source.is_active = TRUE

),

tableau_safe_users AS (
  -- This CTE is for collecting a the list of SAFE Tableau users from the primary Tableau site.
  SELECT user_email
  FROM tableau_group_source
  WHERE site_luid = '2ae725b5-5a7b-40ba-a05c-35b7aa9ab731' -- Main Tableau Site
    AND group_name = 'General SAFE Access'
    AND group_luid = 'e926984d-06de-4536-b572-6d09075a21be' -- General SAFE Access
),

geo_list AS (
  SELECT DISTINCT crm_user_geo
  FROM sfdc_filtered
  WHERE crm_user_geo IS NOT NULL
    AND has_user_geo = TRUE 
),

geo_users AS (
  -- This CTE if for filtering to a list of Salesforce users that have an assigned geo.
  SELECT
    dim_crm_user_id,
    crm_user_geo AS crm_geo,
    user_email,
    'sfdc_user_geo' AS entitlement_basis
  FROM sfdc_filtered
  WHERE has_user_geo = TRUE
    AND has_crm_user_override = FALSE
),

all_accounts AS (
  -- This CTE if for filtering to a list of Salesforce users that have no assigned geo but 
  -- have SAFE access and one of the target Salesforce user roles
  SELECT
    geo_list.crm_user_geo AS crm_geo,
    sfdc_filtered.user_email,
    'tableau_safe_and_sfdc_role' AS entitlement_basis
  FROM sfdc_filtered
  INNER JOIN tableau_safe_users
    ON sfdc_filtered.user_email = tableau_safe_users.user_email
  LEFT JOIN geo_users
    ON sfdc_filtered.dim_crm_user_id = geo_users.dim_crm_user_id
  CROSS JOIN geo_list
  WHERE geo_users.user_email IS NULL
    AND sfdc_filtered.has_global = TRUE
    AND sfdc_filtered.has_pubsec = TRUE
    AND sfdc_filtered.has_crm_user_override = FALSE
),

non_pubsec AS (
  -- This CTE if for filtering to a list of Salesforce users that have no assigned geo but 
  -- have SAFE access, one of the target Salesforce user roles, but do not ave access the PUBSEC geo
  SELECT
    geo_list.crm_user_geo AS crm_geo,
    sfdc_filtered.user_email,
    'tableau_safe_and_sfdc_role_less_pubsec' AS entitlement_basis
  FROM sfdc_filtered
  INNER JOIN tableau_safe_users
    ON sfdc_filtered.user_email = tableau_safe_users.user_email
  LEFT JOIN geo_users
    ON sfdc_filtered.dim_crm_user_id = geo_users.dim_crm_user_id
  CROSS JOIN geo_list
  WHERE geo_users.user_email IS NULL
    AND sfdc_filtered.has_pubsec = FALSE
    AND sfdc_filtered.has_global = TRUE
    AND LOWER(geo_list.crm_user_geo) != LOWER('PUBSEC')
    AND sfdc_filtered.has_crm_user_override = FALSE
),

channel_sfdc_users AS (
  SELECT
    sfdc_filtered.user_email,
    target_geos.target_geos AS crm_geo,
    'all_sfdc_users' AS entitlement_basis
  FROM sfdc_filtered
  LEFT JOIN target_geos
    ON target_geos.target_geos = 'CHANNEL'
  WHERE sfdc_filtered.has_crm_user_override = FALSE
),

non_sfdc_safe AS (
  -- This CTE if for filtering to a list of Tableau that have SAFE access 
  -- but not Salesforce access.
  SELECT
    target_geos.target_geos AS crm_geo,
    tableau_safe_users.user_email,
    'tableau_safe' AS entitlement_basis
  FROM tableau_safe_users
  LEFT JOIN sfdc_filtered
    ON sfdc_filtered.user_email = tableau_safe_users.user_email
  CROSS JOIN target_geos
  WHERE sfdc_filtered.user_email IS NULL
),

pubsec_override AS (
  SELECT
    sfdc_filtered.user_email,
    target_geos.target_geos AS crm_geo,
    'pubsec_override' AS entitlement_basis
  FROM sfdc_filtered
  LEFT JOIN target_geos
    ON target_geos.target_geos = 'PUBSEC'
  WHERE  sfdc_filtered.has_pubsec_user_role_override = TRUE
),

pubsec_user_group_override AS (
  SELECT
    sfdc_filtered.user_email,
    target_geos.target_geos AS crm_geo,
    'pubsec_user_group_override' AS entitlement_basis
  FROM sfdc_filtered
  LEFT JOIN target_geos
    ON target_geos.target_geos = 'PUBSEC'
  WHERE  sfdc_filtered.has_pubsec_user_group = TRUE    
),

crm_user_override AS (
  SELECT
    sfdc_filtered.user_email,
    target_geos.target_geos AS crm_geo,
    'crm_user_override'     AS entitlement_basis
  FROM sfdc_filtered
  CROSS JOIN target_geos
  WHERE sfdc_filtered.has_crm_user_override = TRUE
),

combined_entitlement AS (
  SELECT 
    crm_geo,
    user_email,
    entitlement_basis
  FROM non_pubsec

  UNION ALL

  SELECT 
    crm_geo,
    user_email,
    entitlement_basis
  FROM all_accounts

  UNION ALL

  SELECT DISTINCT
    geo_users.crm_geo,
    geo_users.user_email,
    entitlement_basis
  FROM geo_users

  UNION ALL

  SELECT DISTINCT
    channel_sfdc_users.crm_geo,
    channel_sfdc_users.user_email,
    entitlement_basis
  FROM channel_sfdc_users

  UNION ALL

  SELECT DISTINCT
    non_sfdc_safe.crm_geo,
    non_sfdc_safe.user_email,
    entitlement_basis
  FROM non_sfdc_safe

  UNION ALL

  SELECT DISTINCT
    pubsec_override.crm_geo,
    pubsec_override.user_email,
    entitlement_basis
  FROM pubsec_override
  
  UNION ALL

  SELECT DISTINCT
    pubsec_user_group_override.crm_geo,
    pubsec_user_group_override.user_email,
    entitlement_basis
  FROM pubsec_user_group_override

  UNION ALL

  SELECT DISTINCT
    crm_user_override.crm_geo,
    crm_user_override.user_email,
    entitlement_basis
  FROM crm_user_override

)

-- no changes until here. Add a cte with just the split hierarchy accounts, as all others use the geo model
, upa_accounts AS (
  SELECT
    account.ultimate_parent_account_id,
    account.account_geo AS original_account_geo
  FROM {{ ref('sfdc_account_source') }} AS account
  WHERE account.is_split_hierarchy = TRUE
)

, split_geo_account_users AS (
  SELECT
    upa_accounts.ultimate_parent_account_id,
    users.user_email,
    -- again, we only need to include UPAs when there is a difference in the (child) account geo and user's geo. Otherwise, we defer to the existing geo model
    IFF(upa_accounts.original_account_geo != users.crm_user_geo, TRUE, FALSE) AS is_split_geo,
    -- troubleshooting fields, may be usful to keep for later
    account_team_members.user_id,
    users.crm_user_geo,
    upa_accounts.original_account_geo,
    parent_account.account_geo as parent_account_geo
  FROM upa_accounts
  -- account information for the UPA's (for geo)
  LEFT JOIN {{ ref('sfdc_account_source') }} AS parent_account
    ON upa_accounts.ultimate_parent_account_id = parent_account.account_id
  -- upa account team members will also include all child account users
  LEFT JOIN {{ ref('sfdc_account_team_member_source') }} AS account_team_members
    ON upa_accounts.ultimate_parent_account_id = account_team_members.account_id
  LEFT JOIN {{ ref('dim_crm_user') }} AS users
    ON account_team_members.user_id = users.dim_crm_user_id
  WHERE is_split_geo = TRUE
)

, combined_geo_upa AS (
  SELECT 
    combined_entitlement.user_email,
    combined_entitlement.crm_geo, 
    combined_entitlement.crm_geo AS geo_upa_account_key
  FROM combined_entitlement

  UNION ALL 

  SELECT 
    split_geo_account_users.user_email,
    combined_entitlement.crm_geo, 
    -- union in all of the records with the upa account ids
    split_geo_account_users.ultimate_parent_account_id AS geo_upa_account_key
  FROM combined_entitlement
  LEFT JOIN split_geo_account_users
    ON combined_entitlement.user_email = split_geo_account_users.user_email
)

SELECT 
  combined_geo_upa.user_email,
  combined_geo_upa.crm_geo,
  combined_geo_upa.geo_upa_account_key,
  LISTAGG(combined_entitlement.entitlement_basis,', ') AS entitlement_basis
FROM combined_geo_upa
LEFT JOIN combined_entitlement
  ON combined_geo_upa.user_email = combined_entitlement.user_email
GROUP BY 1, 2, 3
