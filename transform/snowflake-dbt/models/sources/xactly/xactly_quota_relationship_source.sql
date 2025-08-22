WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'quota_relationship') }}

), renamed AS (

	SELECT

		id::VARCHAR                                                         AS quota_relationship_id,
		name::VARCHAR                                                       AS name,
		description::VARCHAR                                                AS description,
		label::VARCHAR                                                      AS label,
		is_active::NUMBER                                                   AS is_active,
		version::NUMBER                                                     AS version,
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