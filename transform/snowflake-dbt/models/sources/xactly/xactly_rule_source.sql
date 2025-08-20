WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'rule') }}

), renamed AS (

	SELECT

		id::NUMBER                                                          AS rule_id,
		name::VARCHAR                                                       AS name,
		description::VARCHAR                                                AS description,
		rule_type::NUMBER                                                   AS rule_type,
		rule_content::VARCHAR                                               AS rule_content,
		primary_rule_id::VARCHAR                                            AS primary_rule_id,
		attainment_measure_id::VARCHAR                                      AS attainment_measure_id,
		pos_relation_id::VARCHAR                                            AS pos_relation_id,
		pos_relation_name::VARCHAR                                          AS pos_relation_name,
		period_type_name::VARCHAR                                           AS period_type_name,
		rate_type::VARCHAR                                                  AS rate_type,
		hold_type::VARCHAR                                                  AS hold_type,
		bonus_type::VARCHAR                                                 AS bonus_type,
		input_type::VARCHAR                                                 AS input_type,
		multiplier::VARCHAR                                                 AS multiplier,
		parse_tree::VARCHAR                                                 AS parse_tree,
		version::NUMBER                                                     AS version,
		version_notes::VARCHAR                                              AS version_notes,
		is_active::NUMBER                                                   AS is_active,
		is_master::NUMBER                                                   AS is_master,
		effective_start_date::DATE                                          AS effective_start_date,
		effective_end_date::DATE                                            AS effective_end_date,
		active_start_date::VARCHAR                                          AS active_start_date,
		active_end_date::VARCHAR                                            AS active_end_date,
		rollable_on_reporting::VARCHAR                                      AS rollable_on_reporting,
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