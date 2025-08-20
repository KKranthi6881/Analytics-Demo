WITH source AS (

	SELECT *
	FROM {{ source('xactly_fivetran', 'credit') }}

), renamed AS (

	SELECT

		amount::FLOAT                                                       AS amount,
		amount_display_symbol::VARCHAR                                      AS amount_display_symbol,
		amount_unit_type_id::NUMBER                                         AS amount_unit_type_id,
		batch_number::VARCHAR                                               AS batch_number,
		business_group_id::NUMBER                                           AS business_group_id,
		created_by_id::VARCHAR                                              AS created_by_id,
		created_by_name::VARCHAR                                            AS created_by_name,
		created_date                                                        AS created_date,
		id::NUMBER                                                          AS credit_id,
		credit_type_id::NUMBER                                              AS credit_type_id,
		credit_type_name::VARCHAR                                           AS credit_type_name,
		customer_id::VARCHAR                                                AS customer_id,
		customer_name::VARCHAR                                              AS customer_name,
		eff_participant_id::NUMBER                                          AS eff_participant_id,
		eff_position_id::NUMBER                                             AS eff_position_id,
		estimated_rel_date::VARCHAR                                         AS estimated_rel_date,
		ever_on_hold::NUMBER                                                AS ever_on_hold,
		geography_id::VARCHAR                                               AS geography_id,
		geography_name::VARCHAR                                             AS geography_name,
		incentive_date::DATE                                                AS incentive_date,
		is_active::NUMBER                                                   AS is_active,
		is_held::NUMBER                                                     AS is_held,
		is_processed::NUMBER                                                AS is_processed,
		is_rollable::NUMBER                                                 AS is_rollable,
		item_code::VARCHAR                                                  AS item_code,
		mgr_eff_part_id::VARCHAR                                            AS mgr_eff_part_id,
		mgr_eff_pos_id::VARCHAR                                             AS mgr_eff_pos_id,
		mgr_master_pos_id::VARCHAR                                          AS mgr_master_pos_id,
		modified_by_id::NUMBER                                              AS modified_by_id,
		modified_by_name::VARCHAR                                           AS modified_by_name,
		modified_date                                                       AS modified_date,
		name::VARCHAR                                                       AS name,
		order_code::VARCHAR                                                 AS order_code,
		order_item_id::NUMBER                                               AS order_item_id,
		participant_id::NUMBER                                              AS participant_id,
		participant_name::VARCHAR                                           AS participant_name,
		period_id::NUMBER                                                   AS period_id,
		period_name::VARCHAR                                                AS period_name,
		plan_id::NUMBER                                                     AS plan_id,
		plan_name::VARCHAR                                                  AS plan_name,
		position_id::NUMBER                                                 AS position_id,
		position_name::VARCHAR                                              AS position_name,
		product_id::VARCHAR                                                 AS product_id,
		product_name::VARCHAR                                               AS product_name,
		reason_code_id::VARCHAR                                             AS reason_code_id,
		reason_code_name::VARCHAR                                           AS reason_code_name,
		release_date::DATE                                                  AS release_date,
		release_group_id::VARCHAR                                           AS release_group_id,
		rollable_on_reporting::NUMBER                                       AS rollable_on_reporting,
		rule_id::NUMBER                                                     AS rule_id,
		rule_name::VARCHAR                                                  AS rule_name,
		run_id::NUMBER                                                      AS run_id,
		source_credit_id::VARCHAR                                           AS source_credit_id,
		source_position_id::NUMBER                                          AS source_position_id,
		src_pos_relation_type_id::NUMBER                                    AS src_pos_relation_type_id,
		sub_batch_number::VARCHAR                                           AS sub_batch_number,
		sub_part_key::VARCHAR                                               AS sub_part_key,
		trans_id::NUMBER                                                    AS trans_id,
		_fivetran_deleted::BOOLEAN                                          AS _fivetran_deleted,
		_fivetran_synced::TIMESTAMP_NTZ                                     AS _fivetran_synced

	FROM source
	
)

SELECT *
FROM renamed