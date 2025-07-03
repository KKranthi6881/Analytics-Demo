{{ config(
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_crm_person', 'prep_crm_person'),
    ('persona_mapping_rules', 'persona_mapping_rules'),
    ('sheetload_persona_mapping_keywords_source', 'sheetload_persona_mapping_keywords_source')
]) }}


, person_base AS (

    SELECT
        prep_crm_person.dim_crm_person_id,
        LOWER(prep_crm_person.title) AS lower_title,
        sheetload_persona_mapping_keywords_source.title_group,
        MAX(CASE WHEN sheetload_persona_mapping_keywords_source.title_group = 'sales_exclusions' 
                 THEN TRUE ELSE FALSE END) 
            OVER (PARTITION BY prep_crm_person.dim_crm_person_id) AS has_sales_exclusion
    FROM prep_crm_person
    LEFT JOIN sheetload_persona_mapping_keywords_source
        ON CONTAINS(LOWER(prep_crm_person.title),sheetload_persona_mapping_keywords_source.title_keyword)
    GROUP BY 1,2,3

)

, title_matches AS (

    SELECT
        person_base.dim_crm_person_id,
        person_base.lower_title,
        person_base.has_sales_exclusion,
        persona_mapping_rules.persona_category,
        persona_mapping_rules.priority_order,
        persona_mapping_rules.description,
        persona_mapping_rules.is_management_indicator,
        -- Apply sales exclusion logic
        CASE 
            WHEN persona_mapping_rules.requires_not_sales_exclusion AND person_base.has_sales_exclusion 
              THEN FALSE
            WHEN persona_mapping_rules.is_management_indicator 
              THEN FALSE  -- Skip management-only rules for persona assignment
            ELSE TRUE
        END AS is_valid_persona_match
    FROM person_base
    INNER JOIN persona_mapping_rules
      ON person_base.title_group = persona_mapping_rules.title_group
        AND persona_mapping_rules.is_active = TRUE

)

, management_flags AS (

    SELECT 
        dim_crm_person_id,
        MAX(is_management_indicator) AS is_management
    FROM title_matches
    GROUP BY 1

)

, priority_scored AS (

    SELECT 
        title_matches.dim_crm_person_id,
        title_matches.lower_title,
        title_matches.persona_category,
        title_matches.priority_order,
        title_matches.description,
        management_flags.is_management,
        ROW_NUMBER() OVER (
            PARTITION BY title_matches.dim_crm_person_id 
            ORDER BY title_matches.priority_order ASC
        ) AS priority_rank
    FROM title_matches
    LEFT JOIN management_flags
      ON title_matches.dim_crm_person_id=management_flags.dim_crm_person_id
    WHERE title_matches.is_valid_persona_match = TRUE
    QUALIFY priority_rank = 1

)

, final AS (

    SELECT
        COALESCE(priority_scored.dim_crm_person_id, prep_crm_person.dim_crm_person_id) AS dim_crm_person_id,
        COALESCE(priority_scored.lower_title, LOWER(prep_crm_person.title)) AS lower_title,
        COALESCE(priority_scored.persona_category, 'Uncategorized') AS persona_category,
        COALESCE(priority_scored.priority_order, 10) AS priority_score,
        COALESCE(priority_scored.description, 'Fallback category for unmatched titles') AS description,
        COALESCE(priority_scored.is_management, FALSE) AS is_management
    FROM prep_crm_person
    LEFT JOIN priority_scored
      ON prep_crm_person.dim_crm_person_id=priority_scored.dim_crm_person_id

)

SELECT *
FROM final