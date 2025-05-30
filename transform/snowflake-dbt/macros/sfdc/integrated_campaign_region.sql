{%- macro integrated_gtm(campaign_region, utm_campaign_region) -%}
    CASE 
      WHEN {{utm_campaign_region}} IS NULL AND {{campaign_region}} IS NOT NULL
       THEN campaign_region
      WHEN UPPER({{utm_campaign_region}}) in ('AMER', 'EMEA', 'APAC', 'JAPAN', 'GLOBAL')
       THEN UPPER({{utm_campaign_type}})
      ELSE 'No Region Set'
    END AS integrated_campaign_type
{%- endmacro -%}
