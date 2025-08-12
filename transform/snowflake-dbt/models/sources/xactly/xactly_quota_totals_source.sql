WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'quota_summary') }}

), renamed AS (

	SELECT

		_fivetran_id::VARCHAR                                               AS quota_summary_id,
		quota_id::NUMBER                                                    AS quota_id,
		participant_id::NUMBER                                              AS participant_id,
		participant_name::VARCHAR                                           AS participant_name,
		position_id::NUMBER                                                 AS position_id,
		position_name::VARCHAR                                              AS position_name,
		eff_position_id::NUMBER                                             AS eff_position_id,
		period_id::NUMBER                                                   AS period_id,
		as_of_period_id::VARCHAR                                            AS as_of_period_id,
		business_group_id::NUMBER                                           AS business_group_id,
		name::VARCHAR                                                       AS name,
		total_amount::FLOAT                                                 AS total_amount,
		amount_unit_type_id::NUMBER                                         AS amount_unit_type_id,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted

	FROM source
	
)

SELECT *
FROM renamed