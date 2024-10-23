{{ config(
    tags=["mnpi_exception"]
) }}

WITH quote AS (

    SELECT
      dim_quote_id,
      quote_number,
      quote_name,
      quote_status,
      quote_entity,
      subscription_action_type,
      professional_services_exception_approval_notes,
      required_approvals_from_asm,
      required_approvals_from_ceo,
      required_approvals_from_vp_of_sales_rd,
      required_approvals_from_cfo,
      required_approvals_from_cs,
      required_approvals_from_legal,
      required_approvals_from_vp_of_channel,
      required_approvals_from_cro,
      required_approvals_from_rd,
      is_primary_quote,
      quote_start_date,
      created_date
    FROM {{ ref('prep_quote') }}

)

{{ dbt_audit(
    cte_ref="quote",
    created_by="@snalamaru",
    updated_by="@rkohnke",
    created_date="2021-01-07",
    updated_date="2024-10-23"
) }}
