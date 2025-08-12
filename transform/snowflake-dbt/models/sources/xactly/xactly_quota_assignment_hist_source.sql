WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'quota_assignment_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS quota_assignment_history_id,
		assignment_id::VARCHAR                                              AS assignment_id,
		quota_id::NUMBER                                                    AS quota_id,
		object_id::NUMBER                                                   AS object_id,
		assignment_name::VARCHAR                                            AS assignment_name,
		assignment_type::NUMBER                                             AS assignment_type,
		description::VARCHAR                                                AS description,
		amount::FLOAT                                                       AS amount,
		amount_unit_type_id::NUMBER                                         AS amount_unit_type_id,
		period_id::NUMBER                                                   AS period_id,
		effective_start_period_id::NUMBER                                   AS effective_start_period_id,
		effective_end_period_id::NUMBER                                     AS effective_end_period_id,
		is_active::NUMBER                                                   AS is_active,
		version::NUMBER                                                     AS version,
		created_date::TIMESTAMP_TZ                                          AS created_date,
		created_by_id::NUMBER                                               AS created_by_id,
		created_by_name::VARCHAR                                            AS created_by_name,
		modified_date::TIMESTAMP_TZ                                         AS modified_date,
		modified_by_id::NUMBER                                              AS modified_by_id,
		modified_by_name::VARCHAR                                           AS modified_by_name,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted

	FROM source
	
)

SELECT *
FROM renamed