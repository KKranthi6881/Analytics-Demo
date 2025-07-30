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

create or replace TABLE STATS_DELIVERY_NATIVE_AD (
	_FIVETRAN_ID VARCHAR(256) NOT NULL,
	CAMPAIGN_CUSTOM_FIELDS VARIANT,
	_FIVETRAN_DELETED BOOLEAN,
	ADVERTISER_ID NUMBER(38,0),
	NATIVE_AD_ID NUMBER(38,0),
	_FIVETRAN_SYNCED TIMESTAMP_TZ(9),
	DATE DATE,
	UNIQ_CONV NUMBER(38,0),
	CONV_CLICK NUMBER(38,0),
	UNIQUE_IMP NUMBER(38,0),
	ECPV NUMBER(38,0),
	REVENUE NUMBER(38,0),
	NATIVEAD VARCHAR(256),
	CONV_IMP_TIME_AVG FLOAT,
	MEASURE_IAS NUMBER(38,0),
	CONV NUMBER(38,0),
	CTR FLOAT,
	ECPA FLOAT,
	ATOS_UNITS FLOAT,
	S_CONV NUMBER(38,0),
	VCOMP_0 NUMBER(38,0),
	PAGE_TIME_15_S NUMBER(38,0),
	VCOMP_75 NUMBER(38,0),
	CONV_IP NUMBER(38,0),
	CLICK NUMBER(38,0),
	PAGE_TIME_UNITS NUMBER(38,0),
	TP_CPM_COST NUMBER(38,0),
	SCONV_IMP NUMBER(38,0),
	ECPM FLOAT,
	VIEW_PERCENT FLOAT,
	ECPE FLOAT,
	ECPC FLOAT,
	ECPCL NUMBER(38,0),
	VCOMP_25 NUMBER(38,0),
	CONV_CLICK_TIME_AVG FLOAT,
	IMP NUMBER(38,0),
	CONV_REV NUMBER(38,0),
	RCPC NUMBER(38,0),
	PAGE_TIME NUMBER(38,0),
	RCPE NUMBER(38,0),
	VCOMP_RATE NUMBER(38,0),
	RCPA NUMBER(38,0),
	RCPM NUMBER(38,0),
	PROFIT NUMBER(38,0),
	CVR FLOAT,
	CONV_IMP_DERIVED NUMBER(38,0),
	COST FLOAT,
	VCOMP_50 NUMBER(38,0),
	CONV_COOKIE NUMBER(38,0),
	VCOMP_95 NUMBER(38,0),
	LTR NUMBER(38,0),
	UNIQUE_IMP_INVERSE_RATE FLOAT,
	TP_CPC_COST NUMBER(38,0),
	STATS_50_V_2_S_IAS NUMBER(38,0),
	ATOS FLOAT,
	RCPCL NUMBER(38,0),
	primary key (_FIVETRAN_ID) rely
);