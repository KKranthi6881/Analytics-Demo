WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'users') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS user_id,
		name::VARCHAR                                                       AS name,
		name::VARCHAR                                                       AS first_name,  -- Changed: using name since first_name doesn't exist
		NULL::VARCHAR                                                       AS last_name,  -- This column doesn't exist in the source table
		email::VARCHAR                                                      AS email,
		NULL::VARCHAR                                                       AS username,  -- This column doesn't exist in the source table
		is_active::NUMBER                                                   AS is_active,
		version::NUMBER                                                     AS version,
		business_group_id::VARCHAR                                          AS business_group_id,  -- Changed: this is VARCHAR in the source table
		created_date::TIMESTAMP_TZ                                          AS created_date,  -- Added explicit casting
		created_by_id::NUMBER                                               AS created_by_id,
		created_by_name::VARCHAR                                            AS created_by_name,
		modified_date::TIMESTAMP_TZ                                         AS modified_date,  -- Added explicit casting
		modified_by_id::NUMBER                                              AS modified_by_id,
		modified_by_name::VARCHAR                                           AS modified_by_name,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced

	FROM source
	
)

SELECT *
FROM renamed