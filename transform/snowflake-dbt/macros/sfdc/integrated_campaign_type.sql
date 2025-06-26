{%- macro integrated_campaign_type(type, utm_campaign_type) -%}
    CASE 
      WHEN {{utm_campaign_type}} IS NULL AND {{type}} IS NOT NULL
       THEN {{type}}
      WHEN lower({{utm_campaign_type}}) in ('webcast', 'workshop', 'trial', 'conference', 'partners', 'prospecting', 'nurture')
       THEN INITCAP({{utm_campaign_type}})
      WHEN lower({{utm_campaign_type}}) = 'gated-content'
       THEN 'Gated Content'
      WHEN lower({{utm_campaign_type}}) = 'paid-social'
       THEN 'Paid Social'
      WHEN lower({{utm_campaign_type}}) = 'ownedevent' or lower({{utm_campaign_type}}) = 'owned-event'
       THEN 'Owned Event'
      WHEN lower({{utm_campaign_type}}) = 'techdemo'
       THEN 'Tech Demo'
      WHEN lower({{utm_campaign_type}}) = 'roundtable' or lower({{utm_campaign_type}}) = 'executiveroundtable' or lower({{utm_campaign_type}}) = 'executive-roundtables'
       THEN 'Executive Roundtables'
      WHEN lower({{utm_campaign_type}}) = 'partner-mdf'
       THEN 'Partner - MDF'
      ELSE 'No Campaign Type Set'
    END AS integrated_campaign_type
{%- endmacro -%}
