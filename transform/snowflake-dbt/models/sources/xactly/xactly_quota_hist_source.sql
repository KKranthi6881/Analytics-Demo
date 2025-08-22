WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'quota_history') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS quota_history_id,
		object_id::NUMBER                                                   AS object_id,
		source_id::VARCHAR                                                  AS source_id,
		name::VARCHAR                                                       AS name,
		description::VARCHAR                                                AS description,
		quota_period_id::NUMBER                                             AS quota_period_id,
		quota_period_name::VARCHAR                                          AS quota_period_name,
		quota_interval_id::VARCHAR                                          AS quota_interval_id,
		quota_interval_name::VARCHAR                                        AS quota_interval_name,
		quota_value::NUMBER                                                 AS quota_value,
		quota_value_unit_type_id::NUMBER                                    AS quota_value_unit_type_id,
		quota_value_unit_type_name::VARCHAR                                 AS quota_value_unit_type_name,
		classification_type::NUMBER                                         AS classification_type,
		classification_name::VARCHAR                                        AS classification_name,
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