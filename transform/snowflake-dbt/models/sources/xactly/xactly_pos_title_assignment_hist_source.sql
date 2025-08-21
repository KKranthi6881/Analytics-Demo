WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'pos_title_assignment_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS pos_title_assignment_history_id,
		object_id::NUMBER                                                   AS object_id,
		position_id::NUMBER                                                 AS position_id,
		position_name::VARCHAR                                              AS position_name,
		title_id::NUMBER                                                    AS title_id,
		title_name::VARCHAR                                                 AS title_name,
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