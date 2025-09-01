
{{config({
    "schema": "legacy"
})}}

WITH source AS (
    -- Use Fivetran ticket tag source instead of parsing from ticket_tags field
    SELECT 
        TICKET_ID,
        TAG_NAME
    FROM {{ ref('zendesk_fivetran_ticket_tag_source') }}

), renamed AS (
    -- Transform TAG_NAME to match legacy TICKET_TAG format: "''tag_name''"  
    SELECT
        ticket_id AS ticket_id,
        PARSE_JSON('"' || '''' || TAG_NAME || '''' || '"') AS ticket_tag
    FROM source

)

SELECT *
FROM renamed