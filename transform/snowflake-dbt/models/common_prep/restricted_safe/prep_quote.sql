WITH sfdc_zqu_quote_source AS (

    SELECT *
    FROM {{ ref('sfdc_zqu_quote_source') }}
    WHERE is_deleted = FALSE

), final AS (

    SELECT
      zqu_quote_id                                  AS dim_quote_id,
      zqu__number                                   AS quote_number,
      zqu_quote_name                                AS quote_name,
      zqu__status                                   AS quote_status,
      zqu__primary                                  AS is_primary_quote,
      quote_entity,
      zqu__start_date                               AS quote_start_date,
      created_date,
      zqu__subscriptiontype                         AS subscription_action_type,
      professional_services_exception_approval_notes,
      required_approvals_from_asm,
      required_approvals_from_ceo,
      required_approvals_from_vp_of_sales_rd,
      required_approvals_from_cfo,
      required_approvals_from_cs,
      required_approvals_from_legal,
      required_approvals_from_vp_of_channel,
      required_approvals_from_cro,
      required_approvals_from_rd
    FROM sfdc_zqu_quote_source

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@snalamaru",
    updated_by="@rkohnke",
    created_date="2021-01-07",
    updated_date="2024-10-23"
) }}