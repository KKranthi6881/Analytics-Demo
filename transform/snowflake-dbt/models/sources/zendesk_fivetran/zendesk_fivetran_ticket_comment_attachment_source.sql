WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_comment_attachment') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS attachment_id,
        ticket_comment_id                                   AS ticket_comment_id,

        --fields
        file_name                                           AS file_name,
        content_url                                         AS content_url,
        mapped_content_url                                  AS mapped_content_url,
        content_type                                        AS content_type,
        size                                                AS file_size_bytes,
        width                                               AS image_width,
        height                                              AS image_height,
        inline                                              AS is_inline,
        deleted                                             AS is_deleted,
        malware_access_override                             AS has_malware_access_override,
        malware_scan_result                                 AS malware_scan_result,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed