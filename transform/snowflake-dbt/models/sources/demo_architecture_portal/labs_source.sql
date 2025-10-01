WITH source AS (

  SELECT *
  FROM {{ source('demo_architecture_portal', 'labs') }}

), renamed AS (

  SELECT
    id::NUMBER                                    AS lab_id,
    NULLIF(date,'')::DATE                         AS lab_date,
    NULLIF(attendance,'')::VARCHAR                AS attendance,
    region::VARCHAR                               AS region,
    NULLIF(topic,'')::VARCHAR                     AS topic,
    NULLIF(sfdc_id,'')::VARCHAR                   AS sfdc_id,
    NULLIF(delivery,'')::VARCHAR                  AS delivery,
    NULLIF(opp,'')::VARCHAR                       AS opp,
    CASE covered_topics
      WHEN '' THEN NULL
      WHEN 'null' THEN NULL
      WHEN '""' THEN NULL
      ELSE TRIM(covered_topics,'" ')::VARCHAR
    END                                           AS covered_topics,
    CASE host_users
      WHEN '' THEN NULL
      WHEN 'null' THEN NULL
      WHEN '""' THEN NULL
      ELSE TRIM(host_users,'" ')::VARCHAR
    END                                           AS host_users,
    CASE managers
      WHEN '' THEN NULL
      WHEN 'null' THEN NULL
      WHEN '""' THEN NULL
      ELSE TRIM(managers,'" ')::VARCHAR
    END                                           AS managers,
    url::VARCHAR                                  AS url,
    test_redemption_count::NUMBER                 AS test_redemption_count,
    import_status::VARCHAR                        AS import_status,
    redemption_count::NUMBER                      AS redemption_count,
    redemption_type::VARCHAR                      AS redemption_type,
    max_test_redemption_count::NUMBER             AS max_test_redemption_count,
    created_at::TIMESTAMP                         AS created_at,
    state::VARCHAR                                AS state,
    redeem_end::TIMESTAMP                         AS redeem_end,
    test_id::VARCHAR                              AS test_id,
    requester_email::VARCHAR                      AS requester_email,
    NULLIF(gitlab_user_id,'')::NUMBER             AS gitlab_user_id,
    TRY_CAST(test_gitlab_group_id AS NUMBER)      AS test_gitlab_group_id,
    TRY_CAST(gitlab_group_id AS NUMBER)           AS gitlab_group_id,
    prod_id::VARCHAR                              AS prod_id,
    max_redemption_count::NUMBER                  AS max_redemption_count,
    NULLIF(gitlab_username,'')::VARCHAR           AS gitlab_username,
    expires_at::TIMESTAMP                         AS expires_at,
    is_self_managed::BOOLEAN                      AS is_self_managed,
    request_type::VARCHAR                         AS request_type,
    TRY_CAST(sm_test_gitlab_group_id AS NUMBER)   AS sm_test_gitlab_group_id,
    TRY_CAST(sm_gitlab_group_id AS NUMBER)        AS sm_gitlab_group_id,
    last_verification_message::VARCHAR            AS last_verification_message,
    last_verified_at::TIMESTAMP                   AS last_verified_at,
    NULLIF(addinfo,'')::VARCHAR                   AS additional_info,
    updated_at::TIMESTAMP                         AS updated_at,
    _sdc_batched_at::TIMESTAMP                    AS _sdc_batched_at,
    _sdc_received_at::TIMESTAMP                   AS _sdc_received_at,
    _sdc_sequence::NUMBER                         AS _sdc_sequence,
    _sdc_table_version::NUMBER                    AS _sdc_table_version

  FROM source

)


SELECT *
FROM renamed
