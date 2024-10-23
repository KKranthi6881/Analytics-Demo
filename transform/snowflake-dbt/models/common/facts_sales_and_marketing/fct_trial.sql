{{ config(
    tags=["mnpi_exception", "product"]
) }}

{{ simple_cte([
    ('prep_trial', 'prep_trial')

]) }}

  
, trials AS (

  SELECT DISTINCT
   --Primary Key-- 
     {{ dbt_utils.generate_surrogate_key(['joined.internal_order_id', 'joined.dim_namespace_id', 'joined.subscription_name', 'joined.order_updated_at']) }} AS trial_pk,

   --Natural Key--
    joined.internal_order_id, 

    --Foreign Keys--
    joined.dim_namespace_id,
    joined.product_rate_plan_id,
    joined.internal_customer_id,
    joined.user_id,
       
    --Other Attributes
    joined.is_gitlab_user,
    joined.user_created_at,
    
    joined.namespace_created_at,
    joined.namespace_type,
  
    joined.is_trial_converted,
    joined.subscription_name,
    joined.subscription_name_slugify, 
    joined.subscription_start_date,
    joined.country,
    joined.company_size, 

    joined.order_created_at,
    joined.order_updated_at,
    joined.trial_start_date, 
    joined.trial_end_date
    
  FROM prep_trial

)

{{ dbt_audit(
    cte_ref="trials",
    created_by="@snalamaru",
    updated_by="@michellecooper",
    created_date="2023-06-30",
    updated_date="2024-10-23"
) }}