{{ config(
  tags=["mnpi_exception"]
  ) }}

with geo_table AS (
  SELECT * 
  FROM {{ ref('ent_sfdc_geo_pubsec_segment') }} AS geo_table
)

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

SELECT DISTINCT
  split_geo_account_users.user_email,
  split_geo_account_users.ultimate_parent_account_id,
  -- for troubleshooting 
  geo_table.entitlement_basis,
  split_geo_account_users.crm_user_geo
FROM split_geo_account_users
LEFT JOIN geo_table
  ON split_geo_account_users.user_email = geo_table.user_email
  