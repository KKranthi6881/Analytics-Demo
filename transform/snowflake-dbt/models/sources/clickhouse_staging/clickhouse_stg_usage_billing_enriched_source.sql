WITH source AS (

  SELECT *
  FROM {{ source('clickhouse_staging','usage_billing_enriched') }}

),

flattened AS (

  SELECT
    PARSE_JSON("$1")['ChargeNumber']::VARCHAR                                                               AS charge_number,
    PARSE_JSON("$1")['ConsumerIds']::ARRAY                                                                  AS consumer_ids,
    PARSE_JSON("$1")['ConsumerIdsKey']::VARCHAR                                                             AS consumer_ids_key,
    PARSE_JSON("$1")['CorrelationId']::VARCHAR                                                              AS correlation_id,
    TRY_TO_TIMESTAMP(PARSE_JSON("$1")['EnrichedAt']::VARCHAR, 'YYYY-MM-DD HH24:MI:SS.FF3')                  AS enriched_at,
    PARSE_JSON("$1")['EnrichmentVersion']::VARCHAR                                                          AS enrichment_version,
    PARSE_JSON("$1")['Entitlements']::ARRAY                                                                 AS entitlements,
    PARSE_JSON("$1")['EventId']::VARCHAR                                                                    AS billing_event_id,
    PARSE_JSON("$1")['EventType']::VARCHAR                                                                  AS event_type,
    PARSE_JSON("$1")['GitlabCredits']::NUMBER(10,4)                                                         AS gitlab_credits,
    PARSE_JSON("$1")['GlobalUserId']::VARCHAR                                                               AS gitlab_global_user_id,
    PARSE_JSON("$1")['HostName']::VARCHAR                                                                   AS host_name,
    TO_TIMESTAMP(PARSE_JSON("$1")['IngestionTimestamp']::NUMBER / 1000000000)                               AS ingestion_at,
    PARSE_JSON("$1")['InstanceId']::VARCHAR                                                                 AS instance_id,
    PARSE_JSON("$1")['Metadata']::VARCHAR                                                                   AS metadata,
    PARSE_JSON("$1")['NamespaceId']::NUMBER                                                                 AS namespace_id,
    PARSE_JSON("$1")['ProjectId']::NUMBER                                                                   AS project_id,
    PARSE_JSON("$1")['Quantity']::NUMBER                                                                    AS usage_quantity,
    PARSE_JSON("$1")['Realm']::VARCHAR                                                                      AS realm,
    PARSE_JSON("$1")['RootNamespaceId']::NUMBER                                                             AS ultimate_parent_namespace_id,
    TO_TIMESTAMP(PARSE_JSON("$1")['Timestamp']::NUMBER / 1000000000)                                        AS event_at,
    PARSE_JSON("$1")['Type']::VARCHAR                                                                       AS billing_entity_type,
    PARSE_JSON("$1")['TypeIdentifier']::VARCHAR                                                             AS billing_entity_id,
    PARSE_JSON("$1")['UniqueInstanceId']::VARCHAR                                                           AS unique_instance_id,
    PARSE_JSON("$1")['UnitOfMeasure']::VARCHAR                                                              AS unit_of_measure,
    PARSE_JSON("$1")['ZuoraAccountNumber']::VARCHAR                                                         AS zuora_account_number,
    TRY_TO_TIMESTAMP(PARSE_JSON("$1")['ZuoraSubscriptionEndDate']::VARCHAR, 'YYYY-MM-DD HH24:MI:SS.FF3')    AS zuora_subscription_end_at,
    PARSE_JSON("$1")['ZuoraSubscriptionId']::VARCHAR                                                        AS zuora_subscription_id,
    PARSE_JSON("$1")['ZuoraSubscriptionName']::VARCHAR                                                      AS zuora_subscription_name,
    TRY_TO_TIMESTAMP(PARSE_JSON("$1")['ZuoraSubscriptionStartDate']::VARCHAR, 'YYYY-MM-DD HH24:MI:SS.FF3')  AS zuora_subscription_start_at,
    date_part::DATE                                                                                         AS partition_date
  FROM source

)

SELECT *
FROM flattened