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
GET_DDL('TABLE', 'RAW.STACK_ADAPT.INSIGHT_CAMPAIGN_CATEGORY')
create or replace TABLE INSIGHT_CAMPAIGN_DEVICE (
	_FIVETRAN_ID VARCHAR(256) NOT NULL,
	CAMPAIGN_CUSTOM_FIELDS VARIANT,
	_FIVETRAN_DELETED BOOLEAN,
	CAMPAIGN_ID NUMBER(38,0),
	_FIVETRAN_SYNCED TIMESTAMP_TZ(9),
	CONV_CLICK NUMBER(38,0),
	ACOMP_25 NUMBER(38,0),
	DEVICETYPE VARCHAR(256),
	LINE_ITEM VARCHAR(256),
	CONV_IMP_TIME_AVG FLOAT,
	PAGE_START NUMBER(38,0),
	CONV NUMBER(38,0),
	CTR FLOAT,
	ECPA FLOAT,
	SUB_ADVERTISER VARCHAR(256),
	S_CONV NUMBER(38,0),
	VCOMP_0 NUMBER(38,0),
	PAGE_TIME_15_S NUMBER(38,0),
	VCOMP_75 NUMBER(38,0),
	CONV_IP NUMBER(38,0),
	TIME_ON_SITE NUMBER(38,0),
	ACOMP_95 NUMBER(38,0),
	ACOMP_50 NUMBER(38,0),
	ECPM FLOAT,
	CAMPAIGN VARCHAR(256),
	VIEW_PERCENT FLOAT,
	ECPE FLOAT,
	ECPC FLOAT,
	END_DATE DATE,
	VCOMP_25 NUMBER(38,0),
	IMP NUMBER(38,0),
	CONV_REV FLOAT,
	PAGE_TIME NUMBER(38,0),
	ACOMP_0 NUMBER(38,0),
	CVR FLOAT,
	START_DATE DATE,
	CONV_IMP_DERIVED NUMBER(38,0),
	COST FLOAT,
	VCOMP_50 NUMBER(38,0),
	CONV_COOKIE NUMBER(38,0),
	VCOMP_95 NUMBER(38,0),
	ENGAGE_RATE FLOAT,
	ACOMP_75 NUMBER(38,0),
	ATOS FLOAT,
	primary key (_FIVETRAN_ID) rely ,
	foreign key (CAMPAIGN_ID) references RAW.STACK_ADAPT.CAMPAIGN(ID) rely
);