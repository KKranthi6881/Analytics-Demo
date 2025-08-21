{% macro map_trial_type(product_rate_plan_id, trial_type_column) %}
    CASE 
      WHEN {{ trial_type_column }} IS NOT NULL THEN {{ trial_type_column }}  -- Preserve existing non-NULL trial_types
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-plan-id' THEN 1
      WHEN {{ product_rate_plan_id }} = 'saas-gitlab-duo-pro-trial-plan-id' THEN 2
      WHEN {{ product_rate_plan_id }} = 'saas-gitlab-duo-enterprise-trial-plan-id' THEN 3
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-paid-customer-plan-id' THEN 4
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-w-duo-enterprise-trial-plan-id' THEN 5
      WHEN {{ product_rate_plan_id }} = 'ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id' THEN 6
      WHEN {{ product_rate_plan_id }} = 'premium-saas-trial-plan-id' THEN 7
      ELSE NULL  -- Handle any other scenarios
    END::INTEGER
{% endmacro %}


