WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'credit_type') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS credit_type_id,
		name::VARCHAR                                                       AS name,
		descr::VARCHAR                                                      AS description,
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