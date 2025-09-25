{{ config(
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

WITH saml_providers AS (
  
    SELECT *
    FROM {{ ref('gitlab_dotcom_saml_providers') }}

)

, identities AS (
  
    SELECT *
    FROM {{ ref('gitlab_dotcom_identities') }}

)

, joined AS (
  
    SELECT 
      saml_providers.saml_provider_id,
      saml_providers.group_id,
      saml_providers.is_enabled,
      saml_providers.certificate_fingerprint,
      saml_providers.sso_url,
      saml_providers.is_enforced_sso,
      saml_providers.is_enforced_group_managed_accounts,
      saml_providers.is_prohibited_outer_forks,
      saml_providers.default_membership_role_id,
      saml_providers.is_disable_password_authentication_for_enterprise_users,
      COUNT(DISTINCT user_id) AS saml_provider_user_count,
      MIN(created_at)         AS first_saml_provider_created_at
    FROM saml_providers
    LEFT JOIN identities 
      ON saml_providers.saml_provider_id = identities.saml_provider_id
      AND {{ filter_out_blocked_users('identities', 'user_id') }}
    {{ dbt_utils.group_by(n=10) }}
)

SELECT *
FROM joined
