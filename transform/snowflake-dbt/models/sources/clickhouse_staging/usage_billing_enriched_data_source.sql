WITH source AS (

  SELECT *
  FROM {{ source('clickhouse_s3','usage_billing_enriched') }}

),

flattened AS (

  SELECT                                  
    parsed_json['ConsumerIds']::ARRAY                                                     AS consumer_ids,
    parsed_json['ConsumerIdsKey']::VARCHAR                                                AS consumer_ids_key,
    parsed_json['CorrelationId']::VARCHAR                                                 AS correlation_id,
    TO_TIMESTAMP(parsed_json['EnrichedAt']::VARCHAR, 'YYYY-MM-DD HH24:MI:SS.FF3')         AS enriched_at,
    parsed_json['EnrichmentVersion']::VARCHAR                                             AS enrichment_version,
    parsed_json['EventId']::VARCHAR                                                       AS event_id,
    parsed_json['EventType']::VARCHAR                                                     AS event_type,
    parsed_json['GitlabUnits']::NUMBER(10,2)                                              AS gitlab_units,
    parsed_json['GlobalUserId']::VARCHAR                                                  AS global_user_id,
    parsed_json['HostName']::VARCHAR                                                      AS host_name,
    parsed_json['InstanceId']::VARCHAR                                                    AS instance_id,
    parsed_json['Metadata']::VARCHAR                                                      AS metadata,
    parsed_json['NamespaceId']::NUMBER                                                    AS namespace_id,
    parsed_json['ProjectId']::NUMBER                                                      AS project_id,
    parsed_json['Quantity']::NUMBER                                                       AS quantity,
    parsed_json['Realm']::VARCHAR                                                         AS realm,
    parsed_json['RootNamespaceId']::NUMBER                                                AS root_namespace_id,
    TO_TIMESTAMP(parsed_json['Timestamp']::NUMBER / 1000000000)                           AS event_timestamp,
    parsed_json['UniqueInstanceId']::VARCHAR                                              AS unique_instance_id,
    parsed_json['UnitOfMeasure']::VARCHAR                                                 AS unit_of_measure,
    parsed_json['ZuoraAccountNumber']::VARCHAR                                            AS zuora_account_number,
    parsed_json['ZuoraSubscriptionId']::VARCHAR                                           AS zuora_subscription_id,
    parsed_json['ZuoraSubscriptionName']::VARCHAR                                         AS zuora_subscription_name,
    date_part::DATE                                                                       AS date_part

  FROM source

  {% if is_incremental() %}

    WHERE date_part >= (SELECT MAX(date_part) FROM {{ this }})

  {% endif %}

)

SELECT *
FROM flattened