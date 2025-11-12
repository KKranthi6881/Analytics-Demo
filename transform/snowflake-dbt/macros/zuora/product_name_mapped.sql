{%- macro product_name_mapped(
    product_rate_plan_charge_name_column,
    product_rate_plan_name_column, 
    product_tier_name_column,
    output_column_name = 'product_name_mapped'
) -%}

CASE
  WHEN {{ product_rate_plan_charge_name_column }} ILIKE '%12x5%' 
    THEN '12x5 US Citizen Support'
  WHEN {{ product_rate_plan_charge_name_column }} ILIKE '%24x7%' 
    THEN '24x7 US Citizen Support'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Duo Enterprise%' 
    THEN 'Duo Enterprise'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Duo Pro%' 
    THEN 'Duo Pro'
  WHEN {{ product_rate_plan_charge_name_column }} ILIKE '%Duo%Amazon%' 
    THEN 'Duo with Amazon Q'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Duo%Amazon%' 
    AND {{ product_rate_plan_charge_name_column }} ILIKE '%Ultimate%' 
    THEN 'Ultimate With Amazon Q'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Assigned Support Engineer%' 
    THEN 'Assigned Support Engineer'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Enterprise Agile Planning%' 
    THEN 'Enterprise Agile Planning'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Success%Essential%' 
    THEN 'Success Essentials'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Success%Advance%' 
    THEN 'Success Advanced'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Success%Plan%Services%' 
    THEN 'Success Signature'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Success%Signature%' 
    THEN 'Success Signature'
  WHEN {{ product_tier_name_column }} ILIKE '%Premium%' 
    THEN 'Premium'
  WHEN {{ product_rate_plan_name_column }} ILIKE '%Dedicated%' 
    THEN 'Dedicated - Ultimate'
  WHEN {{ product_tier_name_column }} ILIKE '%Ultimate%' 
    THEN 'Ultimate'
  WHEN {{ product_tier_name_column }} ILIKE '%Professional Services and Training%' 
    THEN 'Professional Services and Training'
  WHEN {{ product_tier_name_column }} ILIKE '%Storage%' 
    THEN 'Storage'
  WHEN {{ product_tier_name_column }} ILIKE '%Bronze%' 
    OR {{ product_tier_name_column }} ILIKE '%Starter%' 
    THEN 'Bronze/Starter'
  ELSE {{ product_tier_name_column }}
END AS {{ output_column_name }}

{%- endmacro -%}
