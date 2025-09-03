{% macro map_trial_type_name(product_rate_plan_id) %}
    CASE 
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-plan-id' THEN 'Ultimate/Premium'
      WHEN {{ product_rate_plan_id }} = 'saas-gitlab-duo-pro-trial-plan-id' THEN 'DuoPro'
      WHEN {{ product_rate_plan_id }} IN ('saas-gitlab-duo-enterprise-trial-plan-id', 
                                    'ultimate-saas-trial-w-duo-enterprise-trial-plan-id', 
                                    'ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id') THEN 'Duo Enterprise'
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-paid-customer-plan-id' THEN 'Ultimate on Premium'
      WHEN {{ product_rate_plan_id }} = 'premium-saas-trial-plan-id' THEN 'Premium'
      ELSE NULL  -- Handle any other scenarios
    END
{% endmacro %}