WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'co_item_assignment') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS co_item_assignment_id,
		comp_order_item_id::NUMBER                                          AS comp_order_item_id,
		participant_id::NUMBER                                              AS participant_id,
		participant_name::VARCHAR                                           AS participant_name,
		period_id::NUMBER                                                   AS period_id,
		order_code::VARCHAR                                                 AS order_code,
		item_code::VARCHAR                                                  AS item_code,
		order_type_id::VARCHAR                                              AS order_type_id,
		split_amount::FLOAT                                                 AS split_amount,
		split_amount_pct::FLOAT                                             AS split_amount_pct,
		split_amount_unit_type_id::NUMBER                                   AS split_amount_unit_type_id,
		upload_id::NUMBER                                                   AS upload_id,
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