WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'attainment_measure') }}

), renamed AS (

	SELECT

		id::VARCHAR                                                         AS attainment_measure_id,
		created_by_id::NUMBER                                               AS created_by_id,
		created_date                                                        AS created_date,
		description::VARCHAR                                                AS description,
		effective_end_period_id::NUMBER                                     AS effective_end_period_id,
		effective_start_period_id::NUMBER                                   AS effective_start_period_id,
		history_uuid::VARCHAR                                               AS history_uuid,
		is_active::NUMBER                                                   AS is_active,
		master_attainment_measure_id::VARCHAR                               AS master_attainment_measure_id,
		modified_by_id::NUMBER                                              AS modified_by_id,
		modified_date                                                       AS modified_date,
		name::VARCHAR                                                       AS name,
		period_type::VARCHAR                                                AS period_type,
		version::NUMBER                                                     AS version,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced

	FROM source
	
)

SELECT *
FROM renamed