WITH source AS (

    SELECT *
    FROM {{ source('rspec', 'overall_time') }}

), renamed AS (

    SELECT
      commit_hash::VARCHAR                  AS commit,
      commit_time::TIMESTAMP_TZ             AS commit_at_time,
      total_time::FLOAT                     AS total_time_taken_seconds,
      number_of_tests::FLOAT                AS number_of_tests,
      time_per_single_test::FLOAT           AS time_per_single_test_seconds,
      total_queries::FLOAT                  AS total_queries,
      total_query_time::FLOAT               AS total_query_time_seconds,
      total_requests::FLOAT                 AS total_requests,
      _UPDATED_AT::FLOAT                    AS updated_at
    FROM source

)

SELECT *
FROM renamed

create or replace TABLE CREATIVE (
	ID NUMBER(38,0) NOT NULL,
	API_FRAMEWORKS VARIANT,
	_FIVETRAN_DELETED BOOLEAN,
	_FIVETRAN_SYNCED TIMESTAMP_TZ(9),
	CTA_TEXT VARCHAR(256),
	STATUS_DESCRIPTION VARCHAR(256),
	STATUS_CODE VARCHAR(256),
	INPUT_TAGLINE VARCHAR(256),
	INPUT_HEADING VARCHAR(256),
	CHANNEL VARCHAR(256),
	CREATED_AT TIMESTAMP_TZ(9),
	AUDIT_STATUS VARCHAR(256),
	BRANDNAME VARCHAR(256),
	UPDATED_AT TIMESTAMP_TZ(9),
	NAME VARCHAR(256),
	INPUT_LANDING_URL VARCHAR(256),
	STATE VARCHAR(256),
	CLICK_URL VARCHAR(256),
	primary key (ID) rely
);