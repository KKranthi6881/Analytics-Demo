WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'pos_hierarchy_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS pos_hierarchy_history_id,
		object_id::NUMBER                                                   AS object_id,
		from_pos_id::VARCHAR                                                AS from_pos_id,
		from_pos_name::VARCHAR                                              AS from_pos_name,
		to_pos_id::NUMBER                                                   AS to_pos_id,
		to_pos_name::VARCHAR                                                AS to_pos_name,
		pos_hierarchy_type_id::NUMBER                                       AS pos_hierarchy_type_id,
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