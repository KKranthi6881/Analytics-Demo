WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'pos_hierarchy') }}

), renamed AS (

	SELECT

		id::VARCHAR                                                         AS pos_hierarchy_id,
		from_pos_id::VARCHAR                                                AS position_id,  -- Changed: using from_pos_id, position_id doesn't exist in Fivetran
		to_pos_id::VARCHAR                                                  AS parent_position_id,  -- Changed: using to_pos_id, parent_position_id doesn't exist in Fivetran
		pos_hierarchy_type_id::VARCHAR                                      AS hierarchy_type_id,  -- Changed: column name is pos_hierarchy_type_id
		NULL::TIMESTAMP_TZ                                                  AS start_date,  -- This column doesn't exist in the source table
		NULL::TIMESTAMP_TZ                                                  AS end_date,  -- This column doesn't exist in the source table
		is_active::NUMBER                                                   AS is_active,
		created_date::TIMESTAMP_TZ                                          AS created_date,
		created_by_id::NUMBER                                               AS created_by_id,
		modified_date::TIMESTAMP_TZ                                         AS modified_date,
		modified_by_id::NUMBER                                              AS modified_by_id,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted

	FROM source
	
)

SELECT *
FROM renamed