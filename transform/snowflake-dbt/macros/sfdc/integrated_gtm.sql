{%- macro integrated_gtm(gtm_motion, utm_campaign_gtm) -%}
    CASE 
      WHEN LOWER({{ gtm_motion }}) = 'ai throughout the sdlc' OR LOWER({{ utm_campaign_gtm }}) = 'aisdlc'
        THEN 'AI throughout the SDLC'
      WHEN LOWER({{ gtm_motion }}) = 'automated software delivery' OR LOWER({{ utm_campaign_gtm }}) = 'autosd'
        THEN 'Automated Software Delivery'
      WHEN LOWER({{ gtm_motion }}) = 'deployment flexibility' OR LOWER({{ utm_campaign_gtm }}) = 'depflex'
        THEN 'Deployment Flexibility'
      WHEN LOWER({{ gtm_motion }}) = 'developer productivity' OR LOWER({{ utm_campaign_gtm }}) = 'singleappci'
        THEN 'Developer Productivity'
      WHEN LOWER({{ gtm_motion }}) = 'devsecops platform' OR LOWER({{ utm_campaign_gtm }}) = 'devsecopsplat'
        THEN 'DevSecOps Platform'
      WHEN LOWER({{ gtm_motion }}) = 'security & compliance'
        THEN 'Security & Compliance'
      WHEN LOWER({{ utm_campaign_gtm }}) IS NOT NULL
        THEN INITCAP({{ utm_campaign_gtm }})
      ELSE NULL
    END AS integrated_gtm
{%- endmacro -%}