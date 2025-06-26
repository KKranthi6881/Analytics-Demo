{{ simple_cte([
    ('prep_crm_person', 'prep_crm_person'),
    ('sheetload_persona_mapping_keywords_source', 'sheetload_persona_mapping_keywords_source')

]) }}


, person_base AS (

    SELECT
        prep_crm_person.dim_crm_person_id,
        prep_crm_person.title,
        sheetload_persona_mapping_keywords_source.title_group
    FROM prep_crm_person
    LEFT JOIN sheetload_persona_mapping_keywords_source
        ON CONTAINS(prep_crm_person.title,sheetload_persona_mapping_keywords_source.title_keyword)

), title_matches AS (

    SELECT
        person_base.dim_crm_person_id,
        LOWER(person_base.title) AS lower_title,
        MAX(IFF(person_base.title_group = 'security_titles',TRUE,FALSE)) AS security_match,
        MAX(IFF(person_base.title_group = 'short_c_level_titles',TRUE,FALSE)) AS short_c_level_match,
        MAX(IFF(person_base.title_group = 'exact_c_level_titles',TRUE,FALSE)) AS exact_c_level_match,
        MAX(IFF(person_base.title_group = 'c_level_titles',TRUE,FALSE)) AS c_level_match,
        MAX(IFF(person_base.title_group = 'upper_management_titles',TRUE,FALSE)) AS mgmt_match,
        MAX(IFF(person_base.title_group = 'release_change_mgmt_titles',TRUE,FALSE)) AS release_match,
        MAX(IFF(person_base.title_group = 'edu_titles',TRUE,FALSE)) AS edu_match,
        MAX(IFF(person_base.title_group = 'program_mgmt_titles',TRUE,FALSE)) AS program_match,
        MAX(IFF(person_base.title_group = 'sales_exclusions',TRUE,FALSE)) AS sales_exclusion,
        MAX(IFF(person_base.title_group = 'ic_developer_titles',TRUE,FALSE)) AS ic_dev_match,
        MAX(IFF(person_base.title_group = 'non_dev_back_office_titles',TRUE,FALSE)) AS non_dev_back_office_match,
        MAX(IFF(person_base.title_group = 'platform_ops_titles',TRUE,FALSE)) AS platform_ops_match,
        MAX(IFF(person_base.title_group = 'not_enough_info_titles',TRUE,FALSE)) AS not_enough_info_match
    FROM person_base
    GROUP BY 1,2

), priority_scored AS (

    SELECT 
        dim_crm_person_id,
        lower_title,
        security_match,
        c_level_match,
        short_c_level_match,
        exact_c_level_match,
        mgmt_match,
        release_match,
        edu_match,
        program_match,
        ic_dev_match,
        non_dev_back_office_match,
        platform_ops_match,
        not_enough_info_match,
        sales_exclusion,
        CASE
            WHEN security_match = TRUE 
                THEN 1
            WHEN release_match = TRUE 
                THEN 2
            WHEN program_match = TRUE 
                AND sales_exclusion != TRUE 
                THEN 3
            WHEN platform_ops_match = TRUE 
                AND sales_exclusion != TRUE 
                THEN 4
            WHEN edu_match = TRUE 
                THEN 5
            WHEN non_dev_back_office_match = TRUE 
                THEN 6
            WHEN ic_dev_match = TRUE 
                AND sales_exclusion != TRUE 
                THEN 7
            WHEN not_enough_info_match = TRUE 
                THEN 8
            ELSE 9
        END AS priority_score,
        CASE
            WHEN mgmt_match = TRUE
                OR c_level_match = TRUE 
                OR short_c_level_match = TRUE 
                OR exact_c_level_match = TRUE
            THEN TRUE
            ELSE FALSE
        END AS is_management
    FROM title_matches

), categorized_personas AS (

    SELECT 
        dim_crm_person_id,
        lower_title,
        security_match,
        c_level_match,
        short_c_level_match,
        exact_c_level_match,
        mgmt_match,
        release_match,
        edu_match,
        program_match,
        ic_dev_match,
        non_dev_back_office_match,
        platform_ops_match,
        not_enough_info_match,
        sales_exclusion,
        priority_score,
        is_management,
        CASE priority_score
            WHEN 1
                THEN 'Info Security'
            WHEN 2 
                THEN 'Release & Change Mgmt'
            WHEN 3 
                THEN 'Program Management'
            WHEN 4 
                THEN 'Platform / Ops / Infrastructure Engineering'
            WHEN 5 
                THEN 'Education'
            WHEN 6 
                THEN 'Non-Development Back Office'
            WHEN 7 
                THEN 'IC Developer'
            WHEN 8
                THEN 'Not Enough Info'
            ELSE 'Uncategorized'
        END AS persona_category,
        ROW_NUMBER() OVER (PARTITION BY dim_crm_person_id ORDER BY priority_score ASC) AS priority_rank
  FROM priority_scored
  QUALIFY priority_rank = 1


), final AS (

    SELECT
        dim_crm_person_id,
        priority_score,
        persona_category,
        is_management,
        lower_title,
        security_match,
        c_level_match,
        short_c_level_match,
        exact_c_level_match,
        mgmt_match,
        release_match,
        edu_match,
        program_match,
        ic_dev_match,
        non_dev_back_office_match,
        platform_ops_match,
        not_enough_info_match,
        sales_exclusion
    FROM categorized_personas

)

SELECT *
FROM final