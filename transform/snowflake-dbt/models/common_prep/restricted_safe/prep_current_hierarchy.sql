WITH workday_hcm_organization_source AS (

    SELECT *
    FROM {{ ref('workday_hcm_organization_source') }} 
  
  ),

  workday_hcm_worker_source AS (

    SELECT *
    FROM {{ ref('workday_hcm_worker_source') }}
  
  ),

  workday_hcm_person_name_source AS (

    SELECT *
    FROM {{ ref('workday_hcm_person_name_source') }}
  ),

supervisory_org_stage AS (
    SELECT
        id                                             AS team_id,
        organization_code                              AS team_code,
        name                                           AS team_name,
        manager_id                                     AS team_manager_id,
        is_active                                      AS is_team_active,
        superior_organization_id                       AS superior_team_id,
        IFF(top_level_organization_id = id,TRUE,FALSE) AS is_top_level,
        top_level_organization_id,
        CURRENT_DATE                                   AS report_date
    FROM workday_hcm_organization_source
    WHERE type = 'Supervisory'
      AND sub_type IN ('Team', 'Top Level')
      AND availability_date::DATE <= CURRENT_DATE
      AND _fivetran_deleted = FALSE
),

worker_id_map AS (
    SELECT
      id           AS worker_id,
      user_id      AS employee_id,
      first_name   AS preferred_first_name,
      last_name    AS preferred_last_name
    FROM workday_hcm_worker_source
    LEFT JOIN workday_hcm_person_name_source ON id = personal_info_system_id 
      AND 'preferred' = type
),

supervisory_org AS (
    SELECT
        supervisory_org_stage.team_id,
        supervisory_org_stage.team_code,
        supervisory_org_stage.team_name,
        supervisory_org_stage.team_manager_id                AS team_manager_workday_id,
        worker_id_map.employee_id                            AS team_manager_employee_id,
        concat(preferred_first_name,' ',preferred_last_name) AS team_manager_name,
        superior_team_id,
        top_level_organization_id,
        is_top_level,
        is_team_active,
        report_date
    FROM supervisory_org_stage
    LEFT JOIN worker_id_map ON supervisory_org_stage.team_manager_id = worker_id_map.worker_id
),

-- Store all teams for later lookup
all_teams AS (
    SELECT * FROM supervisory_org
),

-- Recursive CTE to build the hierarchy
hierarchy_path AS (
    -- Base case: start with top-level teams
    SELECT
        team_id,
        team_code,
        team_name,
        team_manager_employee_id,
        team_manager_name,
        is_team_active,
        1 AS hierarchy_level,
        ARRAY_CONSTRUCT(team_id) AS team_ids,
        ARRAY_CONSTRUCT(team_code) AS team_codes,
        ARRAY_CONSTRUCT(team_name) AS team_names,
        ARRAY_CONSTRUCT(team_manager_employee_id) AS team_manager_employee_ids,
        ARRAY_CONSTRUCT(team_manager_name) AS team_manager_names
    FROM supervisory_org
    WHERE is_top_level = TRUE
    
    UNION ALL
    
    -- Recursive case: join child teams to their parents
    SELECT
        child.team_id,
        child.team_code,
        child.team_name,
        child.team_manager_employee_id,
        child.team_manager_name,
        child.is_team_active,
        parent.hierarchy_level + 1 AS hierarchy_level,
        ARRAY_APPEND(parent.team_ids, child.team_id) AS team_ids,
        ARRAY_APPEND(parent.team_codes, child.team_code) AS team_codes,
        ARRAY_APPEND(parent.team_names, child.team_name) AS team_names,
        ARRAY_APPEND(parent.team_manager_employee_ids, child.team_manager_employee_id) AS team_manager_employee_ids,
        ARRAY_APPEND(parent.team_manager_names, child.team_manager_name) AS team_manager_names
    FROM supervisory_org AS child
    INNER JOIN hierarchy_path AS parent ON child.superior_team_id = parent.team_id
    WHERE parent.hierarchy_level < 10  -- Limit to 10 levels
),

-- Final result with all hierarchy levels
final AS (
    SELECT 
        h.team_id,
        h.team_code,
        h.team_name,
        h.team_manager_employee_id,
        h.team_manager_name,
        h.is_team_active,
        h.hierarchy_level,
        -- Macro to handle up to 10 levels dynamically
        workday_current_hierarchy_loop(0)
    FROM hierarchy_path h
    -- Join to get level 1 details (index 0 in path array)
    LEFT JOIN all_teams l1 ON l1.team_id = h.team_ids[0]
    -- Join to get level 2 details (if exists)
    LEFT JOIN all_teams l2 ON ARRAY_SIZE(h.team_ids) >= 2 AND l2.team_id = h.team_ids[1]
    -- Join to get level 3 details (if exists)
    LEFT JOIN all_teams l3 ON ARRAY_SIZE(h.team_ids) >= 3 AND l3.team_id = h.team_ids[2]
    -- Join to get level 4 details (if exists)
    LEFT JOIN all_teams l4 ON ARRAY_SIZE(h.team_ids) >= 4 AND l4.team_id = h.team_ids[3]
    -- Join to get level 5 details (if exists)
    LEFT JOIN all_teams l5 ON ARRAY_SIZE(h.team_ids) >= 5 AND l5.team_id = h.team_ids[4]
    -- Join to get level 6 details (if exists)
    LEFT JOIN all_teams l6 ON ARRAY_SIZE(h.team_ids) >= 6 AND l6.team_id = h.team_ids[5]
    -- Join to get level 7 details (if exists)
    LEFT JOIN all_teams l7 ON ARRAY_SIZE(h.team_ids) >= 7 AND l7.team_id = h.team_ids[6]
    -- Join to get level 8 details (if exists)
    LEFT JOIN all_teams l8 ON ARRAY_SIZE(h.team_ids) >= 8 AND l8.team_id = h.team_ids[7]
    -- Join to get level 9 details (if exists)
    LEFT JOIN all_teams l9 ON ARRAY_SIZE(h.team_ids) >= 9 AND l9.team_id = h.team_ids[8]
    -- Join to get level 10 details (if exists)
    LEFT JOIN all_teams l10 ON ARRAY_SIZE(h.team_ids) >= 10 AND l10.team_id = h.team_ids[9]
)

SELECT * FROM final
ORDER BY 
    lvl_1_team_name,
    lvl_2_team_name,
    lvl_3_team_name,
    lvl_4_team_name,
    lvl_5_team_name,
    lvl_6_team_name,
    lvl_7_team_name,
    lvl_8_team_name,
    lvl_9_team_name,
    lvl_10_team_name

