WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'attainment_measure_criteria') }}

), renamed AS (

	SELECT

		id::VARCHAR                                                         AS attainment_measure_criteria_id,
		attainment_measure_id::VARCHAR                                      AS attainment_measure_id,
		criteria_id::NUMBER                                                 AS criteria_id,
		name::VARCHAR                                                       AS name,
		type::VARCHAR                                                       AS type,
		is_active::NUMBER                                                   AS is_active,
		created_date::TIMESTAMP_TZ                                          AS created_date,
		created_by_id::NUMBER                                               AS created_by_id,
		modified_date::TIMESTAMP_TZ                                         AS modified_date,
		modified_by_id::NUMBER                                              AS modified_by_id,
		history_uuid::VARCHAR                                               AS history_uuid,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted

	FROM source
	
)

SELECT *
FROM renamed