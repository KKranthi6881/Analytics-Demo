WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_work_item_dates_sources_dedupe_source') }}
    
), renamed AS (
  
    SELECT
      created_at::TIMESTAMP                           AS created_at,
      updated_at::TIMESTAMP                           AS updated_at,
      issue_id::NUMBER                                AS issue_id,
      namespace_id::NUMBER                            AS namespace_id,
      start_date_is_fixed::BOOLEAN                    AS start_date_is_fixed,
      due_date_is_fixed::BOOLEAN                      AS due_date_is_fixed,
      start_date::DATE                                AS start_date,
      due_date::DATE                                  AS due_date,
      start_date_sourcing_work_item_id::NUMBER        AS start_date_sourcing_work_item_id,
      start_date_sourcing_milestone_id::NUMBER        AS start_date_sourcing_milestone_id,
      due_date_sourcing_work_item_id::NUMBER          AS due_date_sourcing_work_item_id,
      due_date_sourcing_milestone_id::NUMBER          AS due_date_sourcing_milestone_id,
      start_date_fixed::DATE                          AS start_date_fixed,
      due_date_fixed::DATE                            AS due_date_fixed,
      TO_TIMESTAMP_NTZ(_uploaded_at::NUMBER)          AS uploaded_at
      
    FROM source
    
)

SELECT * 
FROM renamed
