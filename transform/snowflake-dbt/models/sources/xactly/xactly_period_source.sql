WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'period') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS period_id,
		name::VARCHAR                                                       AS name,
		name::VARCHAR                                                       AS description,  -- Changed: using name for description since descr doesn't exist
		period_type_id_fk::NUMBER                                           AS period_type_id,  -- Changed: column name is period_type_id_fk
		NULL::VARCHAR                                                       AS period_type_name,  -- This column doesn't exist in the source table
		start_date::DATE                                                    AS start_date,
		end_date::DATE                                                      AS end_date,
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