WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'plan_assignment') }}

), renamed AS (

	SELECT

		id::VARCHAR                                                         AS plan_assignment_id,
		plan_id::VARCHAR                                                    AS plan_id,
		assignment_id::VARCHAR                                              AS participant_id,  -- Changed: using assignment_id, participant_id doesn't exist in Fivetran
		active_start_date::TIMESTAMP_TZ                                     AS start_date,  -- Changed: column name is active_start_date
		active_end_date::TIMESTAMP_TZ                                       AS end_date,  -- Changed: column name is active_end_date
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