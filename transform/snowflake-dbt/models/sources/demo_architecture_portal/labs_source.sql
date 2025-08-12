WITH source AS (

  SELECT *
  FROM {{ source('demo_architecture_portal', 'labs') }}

), renamed AS (

  SELECT
    id::NUMBER                        AS id,
    date::VARCHAR                     AS lab_date,
    attendance::VARCHAR               AS attendance,
    region::VARCHAR                   AS region,
    topic::VARCHAR                    AS topic,
    sfdc_id::VARCHAR                  AS sfdc_id,
    delivery::VARCHAR                 AS delivery,
    opp::VARCHAR                      AS opp,
    covered_topics::VARCHAR           AS covered_topics,
    host_users::VARCHAR               AS host_users, 
    managers::VARCHAR                 AS managers,
    url::VARCHAR                      AS url,
    test_redemption_count::NUMBER     AS test_redemption_count,
    import_status::VARCHAR            AS import_status,
    redemption_count::NUMBER          AS redemption_count,
    redemption_type::VARCHAR          AS redemption_type,
    max_test_redemption_count::NUMBER AS max_test_redemption_count,
    created_at::TIMESTAMP             AS created_at,
    state::VARCHAR                    AS state,
    redeem_end::TIMESTAMP             AS redeem_end,
    test_id::VARCHAR                  AS test_id,
    requester_email::VARCHAR          AS requester_email,
    gitlab_user_id::NUMBER            AS gitlab_user_id,
    test_gitlab_group_id::NUMBER      AS test_gitlab_group_id,
    gitlab_group_id::NUMBER           AS gitlab_group_id,
    prod_id::VARCHAR                  AS prod_id,
    max_redemption_count::NUMBER      AS max_redemption_count,
    gitlab_username::VARCHAR          AS gitlab_username,
    expires_at::TIMESTAMP             AS expires_at,
    is_self_managed::BOOLEAN          AS is_self_managed,
    request_type::VARCHAR             AS request_type,
    sm_test_gitlab_group_id::NUMBER   AS sm_test_gitlab_group_id,
    sm_gitlab_group_id::NUMBER        AS sm_gitlab_group_id,
    last_verification_message::VARCHAR AS last_verification_message,
    last_verified_at::TIMESTAMP       AS last_verified_at,
    addinfo::VARCHAR                  AS addinfo,
    updated_at::TIMESTAMP             AS updated_at,
    _sdc_batched_at::TIMESTAMP        AS _sdc_batched_at,
    _sdc_received_at::TIMESTAMP       AS _sdc_received_at,
    _sdc_sequence::NUMBER             AS _sdc_sequence,
    _sdc_table_version::NUMBER        AS _sdc_table_version

  FROM source

)


SELECT *
FROM renamed
