{{config({
    "schema": "legacy"
  })
}}

{{ simple_cte([
    ('ticket_custom_field_source', 'zendesk_fivetran_ticket_custom_field_source'),
    ('ticket_field_option_source', 'zendesk_fivetran_ticket_field_option_source')
]) }},

ticket_fields_by_title AS (
    -- Get active fields with known titles
    SELECT 
        ticket_custom_field_source.ticket_custom_field_id,
        ticket_custom_field_source.field_title
    FROM ticket_custom_field_source
    -- The original table only has these titles so we filter here
    WHERE ticket_custom_field_source.field_title IN (
        'GitLab.com Account - Category',
        'GitLab.com Account - 2FA Issues Subcategory', 
        '2FA removal target',
        'BPO Reason for Routing to Support',
        'Approval status'
    )
),

ticket_fields_with_options AS (
    -- For active fields: combine field definitions with their options
    SELECT 
        ticket_custom_field_source.ticket_custom_field_id,
        ticket_custom_field_source.field_title AS ticket_form_title,
        ticket_field_option_source.option_name AS ticket_field_name,
        ticket_field_option_source.option_value AS ticket_field_value
    FROM ticket_custom_field_source
    INNER JOIN ticket_field_option_source
        ON ticket_custom_field_source.ticket_custom_field_id = ticket_field_option_source.ticket_custom_field_id
    INNER JOIN ticket_fields_by_title 
        ON ticket_custom_field_source.ticket_custom_field_id = ticket_fields_by_title.ticket_custom_field_id
),

orphaned_product_category_field_with_options AS (
    -- Handle the orphaned "Product Category" field (ID: 20878879161116)
    -- This field was deleted in the custom fields source but its options still exist
    -- We need to create the rows seeing that we can't join on them normally
    SELECT 
        ticket_field_option_source.ticket_custom_field_id,
        'Product Category' AS ticket_form_title,
        ticket_field_option_source.option_name AS ticket_field_name,
        ticket_field_option_source.option_value AS ticket_field_value
    FROM ticket_field_option_source
    WHERE ticket_field_option_source.ticket_custom_field_id = 20878879161116
),

final AS (
    SELECT 
      ticket_custom_field_id, 
      ticket_form_title, 
      ticket_field_name, 
      ticket_field_value
    FROM ticket_fields_with_options
    
    UNION ALL
    
    SELECT 
      ticket_custom_field_id, 
      ticket_form_title, 
      ticket_field_name, 
      ticket_field_value
    FROM orphaned_product_category_field_with_options
)
SELECT 
  ticket_custom_field_id AS ticket_field_id,
  ticket_form_title,
  ticket_field_name,
  ticket_field_value
FROM final


