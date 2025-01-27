WITH base AS (

  SELECT try_parse_json(jsontext) as json_text,
                       uploaded_at
    FROM {{ source('mailgun', 'events_delivered') }}
)
SELECT VALUE:"id"::VARCHAR                          AS id,
       VALUE:"envelope_sender"::VARCHAR             AS envelope_sender,
       VALUE:"envelope_targets"::VARCHAR            AS envelope_targets,
       VALUE:"primary-dkim"::VARCHAR                AS primary-dkim,
       VALUE:"message_headers_from"::VARCHAR        AS message_headers_from,
       VALUE:"message_headers_message-id"::VARCHAR  AS message_headers_message-id,
       VALUE:"message_headers_to"::VARCHAR          AS message_headers_to,
       VALUE:"event"::VARCHAR                       AS event,
       VALUE:"recipient-domain"::VARCHAR            AS recipient-domain,
       VALUE:"recipient-provider"::VARCHAR          AS recipient-provider,
       VALUE:"log-level"::VARCHAR                   AS log-level,
       VALUE:"recipient"::VARCHAR                   AS recipient,
       VALUE:"delivery-status_code"::VARCHAR        AS delivery-status_code,
       VALUE:"delivery-status_mx-host"::VARCHAR     AS delivery-status_mx-host,
       VALUE:"delivery-status_description"::VARCHAR AS delivery-status_description,
       VALUE:"delivery-status_attempt-no"::VARCHAR  AS delivery-status_attempt-no,
       VALUE:"delivery-status_message"::VARCHAR     AS delivery-status_message,
       VALUE:"timestamp"::VARCHAR                   AS timestamp,
       VALUE:"campaigns"::VARCHAR                   AS campaigns,
       VALUE:"reason"::VARCHAR                      AS reason,
       VALUE:"delivery-status_bounce-code"::VARCHAR AS delivery-status_bounce-code,
       VALUE:"delivery-status_bounce-type"::VARCHAR AS delivery-status_bounce-type,
       VALUE:"geolocation_region"::VARCHAR          AS geolocation_region,
       VALUE:"geolocation_city"::VARCHAR            AS geolocation_city,
       VALUE:"geolocation_timezone"::VARCHAR        AS geolocation_timezone,
       VALUE:"geolocation_country"::VARCHAR         AS geolocation_country
       uploaded_at::TIMESTAMP                       AS uploaded_at
  FROM base,
  LATERAL FLATTEN(INPUT => json_text)