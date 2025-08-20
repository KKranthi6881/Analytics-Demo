WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'plan') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS plan_id,
		name::VARCHAR                                                       AS name,
		description::VARCHAR                                                AS description,
		version::NUMBER                                                     AS version,
		is_active::NUMBER                                                   AS is_active,
		period_id::NUMBER                                                   AS period_id,
		created_date                                                        AS created_date,
		created_by_id::NUMBER                                               AS created_by_id,
		created_by_name::VARCHAR                                            AS created_by_name,
		modified_date                                                       AS modified_date,
		modified_by_id::NUMBER                                              AS modified_by_id,
		modified_by_name::VARCHAR                                           AS modified_by_name,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced

	FROM source
	
)

SELECT *
FROM renamed