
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
      employee_id  AS employee_id,
      first_name   AS preferred_first_name,
      last_name    AS preferred_last_name
    FROM workday_hcm_worker_source
    LEFT JOIN workday_hcm_person_name_source ON id = personal_info_system_id 
      AND type='preferred'
  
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

  hierarchy_level_1 AS (


    SELECT
     team_id,
     team_code,
     team_name,
     team_manager_employee_id,
     team_manager_name,
     is_team_active,
     1                          AS hierarchy_level,
     team_name                  AS lvl_1_team_name,
     team_manager_name          AS lvl_1_team_manager_name,
     team_manager_employee_id   AS lvl_1_team_manager_employee_id,
     team_code                  AS lvl_1_team_code,
     team_id                    AS lvl_1_team_id,
     ''                         AS lvl_2_team_name,
     ''                         AS lvl_2_team_manager_name,
     ''                         AS lvl_2_team_manager_employee_id,
     ''                         AS lvl_2_team_code,
     ''                         AS lvl_2_team_id,
     ''                         AS lvl_3_team_name,
     ''                         AS lvl_3_team_manager_name,
     ''                         AS lvl_3_team_manager_employee_id,
     ''                         AS lvl_3_team_code,
     ''                         AS lvl_3_team_id,
     ''                         AS lvl_4_team_name,
     ''                         AS lvl_4_team_manager_name,
     ''                         AS lvl_4_team_manager_employee_id,
     ''                         AS lvl_4_team_code,
     ''                         AS lvl_4_team_id,
     ''                         AS lvl_5_team_name,
     ''                         AS lvl_5_team_manager_name,
     ''                         AS lvl_5_team_manager_employee_id,
     ''                         AS lvl_5_team_code,
     ''                         AS lvl_5_team_id,
     ''                         AS lvl_6_team_name,
     ''                         AS lvl_6_team_manager_name,
     ''                         AS lvl_6_team_manager_employee_id,
     ''                         AS lvl_6_team_code,
     ''                         AS lvl_6_team_id,
     ''                         AS lvl_7_team_name,
     ''                         AS lvl_7_team_manager_name,
     ''                         AS lvl_7_team_manager_employee_id,
     ''                         AS lvl_7_team_code,
     ''                         AS lvl_7_team_id,
     ''                         AS lvl_8_team_name,
     ''                         AS lvl_8_team_manager_name,
     ''                         AS lvl_8_team_manager_employee_id,
     ''                         AS lvl_8_team_code,
     ''                         AS lvl_8_team_id,
     ''                         AS lvl_9_team_name,
     ''                         AS lvl_9_team_manager_name,
     ''                         AS lvl_9_team_manager_employee_id,
     ''                         AS lvl_9_team_code,
     ''                         AS lvl_9_team_id,
     ''                         AS lvl_10_team_name,
     ''                         AS lvl_10_team_manager_name,
     ''                         AS lvl_10_team_manager_employee_id,
     ''                         AS lvl_10_team_code,
     ''                         AS lvl_10_team_id
    FROM supervisory_org
    WHERE is_top_level

  ),

  hierarchy_level_2 AS (

    SELECT 
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      2                                             AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      supervisory_org.team_name                     AS lvl_2_team_name,
      supervisory_org.team_manager_name             AS lvl_2_team_manager_name,
      supervisory_org.team_manager_employee_id      AS lvl_2_team_manager_employee_id,
      supervisory_org.team_code                     AS lvl_2_team_code,
      supervisory_org.team_id                       AS lvl_2_team_id,
      ''                                            AS lvl_3_team_name,
      ''                                            AS lvl_3_team_manager_name,
      ''                                            AS lvl_3_team_manager_employee_id,
      ''                                            AS lvl_3_team_code,
      ''                                            AS lvl_3_team_id,
      ''                                            AS lvl_4_team_name,
      ''                                            AS lvl_4_team_manager_name,
      ''                                            AS lvl_4_team_manager_employee_id,
      ''                                            AS lvl_4_team_code,
      ''                                            AS lvl_4_team_id,
      ''                                            AS lvl_5_team_name,
      ''                                            AS lvl_5_team_manager_name,
      ''                                            AS lvl_5_team_manager_employee_id,
      ''                                            AS lvl_5_team_code,
      ''                                            AS lvl_5_team_id,
      ''                                            AS lvl_6_team_name,
      ''                                            AS lvl_6_team_manager_name,
      ''                                            AS lvl_6_team_manager_employee_id,
      ''                                            AS lvl_6_team_code,
      ''                                            AS lvl_6_team_id,
      ''                                            AS lvl_7_team_name,
      ''                                            AS lvl_7_team_manager_name,
      ''                                            AS lvl_7_team_manager_employee_id,
      ''                                            AS lvl_7_team_code,
      ''                                            AS lvl_7_team_id,
      ''                                            AS lvl_8_team_name,
      ''                                            AS lvl_8_team_manager_name,
      ''                                            AS lvl_8_team_manager_employee_id,
      ''                                            AS lvl_8_team_code,
      ''                                            AS lvl_8_team_id,
      ''                                            AS lvl_9_team_name,
      ''                                            AS lvl_9_team_manager_name,
      ''                                            AS lvl_9_team_manager_employee_id,
      ''                                            AS lvl_9_team_code,
      ''                                            AS lvl_9_team_id,
      ''                                            AS lvl_10_team_name,
      ''                                            AS lvl_10_team_manager_name,
      ''                                            AS lvl_10_team_manager_employee_id,
      ''                                            AS lvl_10_team_code,
      ''                                            AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_1 ON supervisory_org.superior_team_id = hierarchy_level_1.team_id
  
  ),

  hierarchy_level_3 AS (

    SELECT 
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      3                                         AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      supervisory_org.team_name                 AS lvl_3_team_name,
      supervisory_org.team_manager_name         AS lvl_3_team_manager_name,
      supervisory_org.team_manager_employee_id  AS lvl_3_team_manager_employee_id,
      supervisory_org.team_code                 AS lvl_3_team_code,
      supervisory_org.team_id                   AS lvl_3_team_id,
      ''                                        AS lvl_4_team_name,
      ''                                        AS lvl_4_team_manager_name,
      ''                                        AS lvl_4_team_manager_employee_id,
      ''                                        AS lvl_4_team_code,
      ''                                        AS lvl_4_team_id,
      ''                                        AS lvl_5_team_name,
      ''                                        AS lvl_5_team_manager_name,
      ''                                        AS lvl_5_team_manager_employee_id,
      ''                                        AS lvl_5_team_code,
      ''                                        AS lvl_5_team_id,
      ''                                        AS lvl_6_team_name,
      ''                                        AS lvl_6_team_manager_name,
      ''                                        AS lvl_6_team_manager_employee_id,
      ''                                        AS lvl_6_team_code,
      ''                                        AS lvl_6_team_id,
      ''                                        AS lvl_7_team_name,
      ''                                        AS lvl_7_team_manager_name,
      ''                                        AS lvl_7_team_manager_employee_id,
      ''                                        AS lvl_7_team_code,
      ''                                        AS lvl_7_team_id,
      ''                                        AS lvl_8_team_name,
      ''                                        AS lvl_8_team_manager_name,
      ''                                        AS lvl_8_team_manager_employee_id,
      ''                                        AS lvl_8_team_code,
      ''                                        AS lvl_8_team_id,
      ''                                        AS lvl_9_team_name,
      ''                                        AS lvl_9_team_manager_name,
      ''                                        AS lvl_9_team_manager_employee_id,
      ''                                        AS lvl_9_team_code,
      ''                                        AS lvl_9_team_id,
      ''                                        AS lvl_10_team_name,
      ''                                        AS lvl_10_team_manager_name,
      ''                                        AS lvl_10_team_manager_employee_id,
      ''                                        AS lvl_10_team_code,
      ''                                        AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_2 ON supervisory_org.superior_team_id = hierarchy_level_2.team_id


  ),

  hierarchy_level_4 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      4                                            AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      supervisory_org.team_name                   AS lvl_4_team_name,
      supervisory_org.team_manager_name           AS lvl_4_team_manager_name,
      supervisory_org.team_manager_employee_id    AS lvl_4_team_manager_employee_id,
      supervisory_org.team_code                   AS lvl_4_team_code,
      supervisory_org.team_id                     AS lvl_4_team_id,
      ''                                          AS lvl_5_team_name,
      ''                                          AS lvl_5_team_manager_name,
      ''                                          AS lvl_5_team_manager_employee_id,
      ''                                          AS lvl_5_team_code,
      ''                                          AS lvl_5_team_id,
      ''                                          AS lvl_6_team_name,
      ''                                          AS lvl_6_team_manager_name,
      ''                                          AS lvl_6_team_manager_employee_id,
      ''                                          AS lvl_6_team_code,
      ''                                          AS lvl_6_team_id,
      ''                                          AS lvl_7_team_name,
      ''                                          AS lvl_7_team_manager_name,
      ''                                          AS lvl_7_team_manager_employee_id,
      ''                                          AS lvl_7_team_code,
      ''                                          AS lvl_7_team_id,
      ''                                          AS lvl_8_team_name,
      ''                                          AS lvl_8_team_manager_name,
      ''                                          AS lvl_8_team_manager_employee_id,
      ''                                          AS lvl_8_team_code,
      ''                                          AS lvl_8_team_id,
      ''                                          AS lvl_9_team_name,
      ''                                          AS lvl_9_team_manager_name,
      ''                                          AS lvl_9_team_manager_employee_id,
      ''                                          AS lvl_9_team_code,
      ''                                          AS lvl_9_team_id,
      ''                                          AS lvl_10_team_name,
      ''                                          AS lvl_10_team_manager_name,
      ''                                          AS lvl_10_team_manager_employee_id,
      ''                                          AS lvl_10_team_code,
      ''                                          AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_3 ON supervisory_org.superior_team_id = hierarchy_level_3.team_id
    
  ),
    
  hierarchy_level_5 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      5                                           AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,  
      supervisory_org.team_name                   AS lvl_5_team_name,
      supervisory_org.team_manager_name           AS lvl_5_team_manager_name,
      supervisory_org.team_manager_employee_id    AS lvl_5_team_manager_employee_id,
      supervisory_org.team_code                   AS lvl_5_team_code,
      supervisory_org.team_id                     AS lvl_5_team_id,  
      ''                                          AS lvl_6_team_name,
      ''                                          AS lvl_6_team_manager_name,
      ''                                          AS lvl_6_team_manager_employee_id,
      ''                                          AS lvl_6_team_code,
      ''                                          AS lvl_6_team_id,
      ''                                          AS lvl_7_team_name,
      ''                                          AS lvl_7_team_manager_name,
      ''                                          AS lvl_7_team_manager_employee_id,
      ''                                          AS lvl_7_team_code,
      ''                                          AS lvl_7_team_id,
      ''                                          AS lvl_8_team_name,
      ''                                          AS lvl_8_team_manager_name,
      ''                                          AS lvl_8_team_manager_employee_id,
      ''                                          AS lvl_8_team_code,
      ''                                          AS lvl_8_team_id,
      ''                                          AS lvl_9_team_name,
      ''                                          AS lvl_9_team_manager_name,
      ''                                          AS lvl_9_team_manager_employee_id,
      ''                                          AS lvl_9_team_code,
      ''                                          AS lvl_9_team_id,
      ''                                          AS lvl_10_team_name,
      ''                                          AS lvl_10_team_manager_name,
      ''                                          AS lvl_10_team_manager_employee_id,
      ''                                          AS lvl_10_team_code,
      ''                                          AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_4 ON supervisory_org.superior_team_id = hierarchy_level_4.team_id

  ),

  hierarchy_level_6 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      6                                           AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,
      lvl_5_team_name,
      lvl_5_team_manager_name,
      lvl_5_team_manager_employee_id,
      lvl_5_team_code,
      lvl_5_team_id,
      supervisory_org.team_name                    AS lvl_6_team_name,
      supervisory_org.team_manager_name            AS lvl_6_team_manager_name,
      supervisory_org.team_manager_employee_id     AS lvl_6_team_manager_employee_id,
      supervisory_org.team_code                    AS lvl_6_team_code,
      supervisory_org.team_id                      AS lvl_6_team_id,      
      ''                                           AS lvl_7_team_name,
      ''                                           AS lvl_7_team_manager_name,
      ''                                           AS lvl_7_team_manager_employee_id,
      ''                                           AS lvl_7_team_code,
      ''                                           AS lvl_7_team_id,
      ''                                           AS lvl_8_team_name,
      ''                                           AS lvl_8_team_manager_name,
      ''                                           AS lvl_8_team_manager_employee_id,
      ''                                           AS lvl_8_team_code,
      ''                                           AS lvl_8_team_id,
      ''                                           AS lvl_9_team_name,
      ''                                           AS lvl_9_team_manager_name,
      ''                                           AS lvl_9_team_manager_employee_id,
      ''                                           AS lvl_9_team_code,
      ''                                           AS lvl_9_team_id,
      ''                                           AS lvl_10_team_name,
      ''                                           AS lvl_10_team_manager_name,
      ''                                           AS lvl_10_team_manager_employee_id,
      ''                                           AS lvl_10_team_code,
      ''                                           AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_5 ON supervisory_org.superior_team_id = hierarchy_level_5.team_id

  ),

  hierarchy_level_7 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      7                                           AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,
      lvl_5_team_name,
      lvl_5_team_manager_name,
      lvl_5_team_manager_employee_id,
      lvl_5_team_code,
      lvl_5_team_id,
      lvl_6_team_name,
      lvl_6_team_manager_name,
      lvl_6_team_manager_employee_id,
      lvl_6_team_code,
      lvl_6_team_id,
      supervisory_org.team_name                   AS lvl_7_team_name,
      supervisory_org.team_manager_name           AS lvl_7_team_manager_name,
      supervisory_org.team_manager_employee_id    AS lvl_7_team_manager_employee_id,
      supervisory_org.team_code                   AS lvl_7_team_code,
      supervisory_org.team_id                     AS lvl_7_team_id,
      ''                                          AS lvl_8_team_name,
      ''                                          AS lvl_8_team_manager_name,
      ''                                          AS lvl_8_team_manager_employee_id,
      ''                                          AS lvl_8_team_code,
      ''                                          AS lvl_8_team_id,
      ''                                          AS lvl_9_team_name,
      ''                                          AS lvl_9_team_manager_name,
      ''                                          AS lvl_9_team_manager_employee_id,
      ''                                          AS lvl_9_team_code,
      ''                                          AS lvl_9_team_id,
      ''                                          AS lvl_10_team_name,
      ''                                          AS lvl_10_team_manager_name,
      ''                                          AS lvl_10_team_manager_employee_id,
      ''                                          AS lvl_10_team_code,
      ''                                          AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_6 ON supervisory_org.superior_team_id = hierarchy_level_6.team_id

  ),

  hierarchy_level_8 as (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      8                                           AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,
      lvl_5_team_name,
      lvl_5_team_manager_name,
      lvl_5_team_manager_employee_id,
      lvl_5_team_code,
      lvl_5_team_id,
      lvl_6_team_name,
      lvl_6_team_manager_name,
      lvl_6_team_manager_employee_id,
      lvl_6_team_code,
      lvl_6_team_id,
      lvl_7_team_name,
      lvl_7_team_manager_name,
      lvl_7_team_manager_employee_id,
      lvl_7_team_code,
      lvl_7_team_id,
      supervisory_org.team_name                   AS lvl_8_team_name,
      supervisory_org.team_manager_name           AS lvl_8_team_manager_name,
      supervisory_org.team_manager_employee_id    AS lvl_8_team_manager_employee_id,
      supervisory_org.team_code                   AS lvl_8_team_code,
      supervisory_org.team_id                     AS lvl_8_team_id,
      ''                                          AS lvl_9_team_name,
      ''                                          AS lvl_9_team_manager_name,
      ''                                          AS lvl_9_team_manager_employee_id,
      ''                                          AS lvl_9_team_code,
      ''                                          AS lvl_9_team_id,
      ''                                          AS lvl_10_team_name,
      ''                                          AS lvl_10_team_manager_name,
      ''                                          AS lvl_10_team_manager_employee_id,
      ''                                          AS lvl_10_team_code,
      ''                                          AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_7 ON supervisory_org.superior_team_id = hierarchy_level_7.team_id

  ),

  hierarchy_level_9 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      9                                           AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,
      lvl_5_team_name,
      lvl_5_team_manager_name,
      lvl_5_team_manager_employee_id,
      lvl_5_team_code,
      lvl_5_team_id,
      lvl_6_team_name,
      lvl_6_team_manager_name,
      lvl_6_team_manager_employee_id,
      lvl_6_team_code,
      lvl_6_team_id,
      lvl_7_team_name,
      lvl_7_team_manager_name,
      lvl_7_team_manager_employee_id,
      lvl_7_team_code,
      lvl_7_team_id,
      lvl_8_team_name,
      lvl_8_team_manager_name,
      lvl_8_team_manager_employee_id,
      lvl_8_team_code,
      lvl_8_team_id,
      supervisory_org.team_name                            AS lvl_9_team_name,
      supervisory_org.team_manager_name                    AS lvl_9_team_manager_name,
      supervisory_org.team_manager_employee_id             AS lvl_9_team_manager_employee_id,
      supervisory_org.team_code                            AS lvl_9_team_code,
      supervisory_org.team_id                              AS lvl_9_team_id,
      ''                                                   AS lvl_10_team_name,
      ''                                                   AS lvl_10_team_manager_name,
      ''                                                   AS lvl_10_team_manager_employee_id,
      ''                                                   AS lvl_10_team_code,
      ''                                                   AS lvl_10_team_id
    FROM supervisory_org
    INNER JOIN hierarchy_level_8 ON supervisory_org.superior_team_id = hierarchy_level_8.team_id

  ),

  hierarchy_level_10 AS (

    SELECT
      supervisory_org.team_id,
      supervisory_org.team_code,
      supervisory_org.team_name,
      supervisory_org.team_manager_employee_id,
      supervisory_org.team_manager_name,
      supervisory_org.is_team_active,
      10                                                   AS hierarchy_level,
      lvl_1_team_name,
      lvl_1_team_manager_name,
      lvl_1_team_manager_employee_id,
      lvl_1_team_code,
      lvl_1_team_id,
      lvl_2_team_name,
      lvl_2_team_manager_name,
      lvl_2_team_manager_employee_id,
      lvl_2_team_code,
      lvl_2_team_id,
      lvl_3_team_name,
      lvl_3_team_manager_name,
      lvl_3_team_manager_employee_id,
      lvl_3_team_code,
      lvl_3_team_id,
      lvl_4_team_name,
      lvl_4_team_manager_name,
      lvl_4_team_manager_employee_id,
      lvl_4_team_code,
      lvl_4_team_id,
      lvl_5_team_name,
      lvl_5_team_manager_name,
      lvl_5_team_manager_employee_id,
      lvl_5_team_code,
      lvl_5_team_id,
      lvl_6_team_name,
      lvl_6_team_manager_name,
      lvl_6_team_manager_employee_id,
      lvl_6_team_code,
      lvl_6_team_id,
      lvl_7_team_name,
      lvl_7_team_manager_name,
      lvl_7_team_manager_employee_id,
      lvl_7_team_code,
      lvl_7_team_id,
      lvl_8_team_name,
      lvl_8_team_manager_name,
      lvl_8_team_manager_employee_id,
      lvl_8_team_code,
      lvl_8_team_id,
      lvl_9_team_name,
      lvl_9_team_manager_name,
      lvl_9_team_manager_employee_id,
      lvl_9_team_code,
      lvl_9_team_id,
      supervisory_org.team_name                                     AS lvl_10_team_name,
      supervisory_org.team_manager_name                             AS lvl_10_team_manager_name,
      supervisory_org.team_manager_employee_id                      AS lvl_10_team_manager_employee_id,
      supervisory_org.team_code                                     AS lvl_10_team_code,
      supervisory_org.team_id                                       AS lvl_10_team_id,
    FROM supervisory_org
    INNER JOIN hierarchy_level_9 ON supervisory_org.superior_team_id = hierarchy_level_9.team_id

  ), 
  
  final AS (

    select * 
    from hierarchy_level_1
    
    union all 
    
    select *
    from hierarchy_level_2
    
    union all 
    
    select *
    from hierarchy_level_3
    
    union all 
    
    select *
    from hierarchy_level_4
    
    union all 
    
    select *
    from hierarchy_level_5
    
    union all 
    
    select *
    from hierarchy_level_6
    
    union all 
    
    select *
    from hierarchy_level_7
    
    union all 
    
    select *
    from hierarchy_level_8
    
    union all 
    
    select *
    from hierarchy_level_9
    
    union all 
    
    select *
    from hierarchy_level_10
    
    order by 
    lvl_1_team_manager_name,
    lvl_2_team_manager_name,
    lvl_3_team_manager_name,
    lvl_4_team_manager_name,
    lvl_5_team_manager_name,
    lvl_6_team_manager_name,
    lvl_7_team_manager_name,
    lvl_8_team_manager_name,
    lvl_9_team_manager_name,
    lvl_10_team_manager_name
  
  )

SELECT *
FROM final

