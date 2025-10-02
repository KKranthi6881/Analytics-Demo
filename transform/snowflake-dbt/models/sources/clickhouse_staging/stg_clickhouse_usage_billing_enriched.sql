WITH source AS (

  SELECT *
  FROM {{ source('clickhouse_s3','usage_billing_enriched') }}

),

SELECT *
  FROM {{ source('clickhouse_s3','usage_billing_enriched') }}
),
flattened AS (

  SELECT    
    PARSE_JSON("$1")['ConsumerIds']::ARRAY                                                     AS consumer_ids,
    PARSE_JSON("$1")['ConsumerIdsKey']::VARCHAR                                                AS consumer_ids_key,
    PARSE_JSON("$1")['CorrelationId']::VARCHAR                                                 AS correlation_id,
    TO_TIMESTAMP(PARSE_JSON("$1")['EnrichedAt']::VARCHAR, 'YYYY-MM-DD HH24:MI:SS.FF3')         AS enriched_at,
    PARSE_JSON("$1")['EnrichmentVersion']::VARCHAR                                             AS enrichment_version,
    PARSE_JSON("$1")['EventId']::VARCHAR                                                       AS event_id,
    PARSE_JSON("$1")['EventType']::VARCHAR                                                     AS event_type,
    PARSE_JSON("$1")['GitlabUnits']::NUMBER(10,2)                                              AS gitlab_units,
    PARSE_JSON("$1")['GlobalUserId']::VARCHAR                                                  AS global_user_id,
    PARSE_JSON("$1")['HostName']::VARCHAR                                                      AS host_name,
    PARSE_JSON("$1")['InstanceId']::VARCHAR                                                    AS instance_id,
    PARSE_JSON("$1")['Metadata']::VARCHAR                                                      AS metadata,
    PARSE_JSON("$1")['NamespaceId']::NUMBER                                                    AS namespace_id,
    PARSE_JSON("$1")['ProjectId']::NUMBER                                                      AS project_id,
    PARSE_JSON("$1")['Quantity']::NUMBER                                                       AS quantity,
    PARSE_JSON("$1")['Realm']::VARCHAR                                                         AS realm,
    PARSE_JSON("$1")['RootNamespaceId']::NUMBER                                                AS root_namespace_id,
    TO_TIMESTAMP(PARSE_JSON("$1")['Timestamp']::NUMBER / 1000000000)                           AS event_timestamp,
    PARSE_JSON("$1")['UniqueInstanceId']::VARCHAR                                              AS unique_instance_id,
    PARSE_JSON("$1")['UnitOfMeasure']::VARCHAR                                                 AS unit_of_measure,
    PARSE_JSON("$1")['ZuoraAccountNumber']::VARCHAR                                            AS zuora_account_number,
    PARSE_JSON("$1")['ZuoraSubscriptionId']::VARCHAR                                           AS zuora_subscription_id,
    PARSE_JSON("$1")['ZuoraSubscriptionName']::VARCHAR                                         AS zuora_subscription_name,
    date_part::DATE                                                                            AS date_part
  FROM source
  {% if is_incremental() %}
WHERE date_part >= (SELECT MAX(date_part) FROM {{ this }})

  {% endif %}
)
SELECT *
FROM flattened

