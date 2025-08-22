WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'pos_hierarchy_type_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS pos_hierarchy_type_history_id,
		object_id::NUMBER                                                   AS object_id,
		pos_hierarchy_type_name::VARCHAR                                    AS pos_hierarchy_type_name,
		pos_hierarchy_type_disp_name::VARCHAR                               AS pos_hierarchy_type_disp_name,
		descr::VARCHAR                                                      AS description,
		is_active::NUMBER                                                   AS is_active,
		is_master::NUMBER                                                   AS is_master,
		version::NUMBER                                                     AS version,
		effective_start_date::DATE                                          AS effective_start_date,
		effective_end_date::DATE                                            AS effective_end_date,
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