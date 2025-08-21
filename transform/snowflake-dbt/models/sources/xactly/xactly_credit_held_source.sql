WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'credit_summary') }}

), renamed AS (

	SELECT

		_fivetran_id::VARCHAR                                               AS credit_summary_id,
		participant_id::NUMBER                                              AS participant_id,
		position_id::NUMBER                                                 AS position_id,
		eff_position_id::NUMBER                                             AS eff_position_id,
		period_id::NUMBER                                                   AS period_id,
		as_of_period_id::VARCHAR                                            AS as_of_period_id,
		business_group_id::NUMBER                                           AS business_group_id,
		name::VARCHAR                                                       AS name,
		credit_type_name::VARCHAR                                           AS credit_type_name,
		total_amount::FLOAT                                                 AS total_amount,
		amount_unit_type_id::NUMBER                                         AS amount_unit_type_id,
		is_held::NUMBER                                                     AS is_held,
		ever_on_hold::NUMBER                                                AS ever_on_hold,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted

	FROM source
	
)

SELECT *
FROM renamed
WHERE is_held = 1