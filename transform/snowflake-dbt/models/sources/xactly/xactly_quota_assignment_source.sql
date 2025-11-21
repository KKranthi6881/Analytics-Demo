WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'quota_assignment') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS quota_assignment_id,
		amount_unit_type_id::NUMBER                                         AS amount_unit_type_id,
		period_id::NUMBER                                                   AS period_id,
		quota_id::NUMBER                                                    AS quota_id,
		effective_end_period_id::NUMBER                                     AS effective_end_period_id,
		effective_start_period_id::NUMBER                                   AS effective_start_period_id,
		amount::FLOAT                                                       AS amount,
		assignment_id::VARCHAR                                              AS assignment_id,
		assignment_name::VARCHAR                                            AS assignment_name,
		assignment_type::VARCHAR                                            AS assignment_type,
		created_by_id::NUMBER                                               AS created_by_id

	FROM source
	
)

SELECT *
FROM renamed