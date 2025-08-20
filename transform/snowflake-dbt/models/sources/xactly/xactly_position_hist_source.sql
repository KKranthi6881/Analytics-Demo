WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'position_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS position_history_id,
		object_id::NUMBER                                                   AS object_id,
		name::VARCHAR                                                       AS name,
		descr::VARCHAR                                                      AS description,
		participant_id::VARCHAR                                             AS participant_id,
		business_group_id::NUMBER                                           AS business_group_id,
		title_id::VARCHAR                                                   AS title_id,
		master_position_id::VARCHAR                                         AS master_position_id,
		parent_position_id::VARCHAR                                         AS parent_position_id,
		parent_record_id::VARCHAR                                           AS parent_record_id,
		pos_group_id::VARCHAR                                               AS pos_group_id,
		is_active::NUMBER                                                   AS is_active,
		is_master::NUMBER                                                   AS is_master,
		version::NUMBER                                                     AS version,
		effective_start_date::DATE                                          AS effective_start_date,
		effective_end_date::DATE                                            AS effective_end_date,
		credit_start_date::VARCHAR                                          AS credit_start_date,
		credit_end_date::VARCHAR                                            AS credit_end_date,
		incent_st_date::VARCHAR                                             AS incent_st_date,
		incent_end_date::VARCHAR                                            AS incent_end_date,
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