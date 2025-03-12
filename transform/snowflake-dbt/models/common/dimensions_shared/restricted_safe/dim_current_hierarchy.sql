WITH source AS (

  SELECT *
  FROM {{ ref('prep_current_hierarchy') }}

),
final AS (
    SELECT
        -- Primary key
        team_id AS team_dim_id,
        
        -- Team attributes
        team_code,
        team_name,
        team_manager_employee_id,
        team_manager_name,
        is_team_active,
        hierarchy_level,
        
        -- Hierarchy information
        lvl_1_team_id,
        lvl_1_team_code,
        lvl_1_team_name,
        lvl_1_team_manager_employee_id,
        lvl_1_team_manager_name,
        
        lvl_2_team_id,
        lvl_2_team_code,
        lvl_2_team_name,
        lvl_2_team_manager_employee_id,
        lvl_2_team_manager_name,
        
        lvl_3_team_id,
        lvl_3_team_code,
        lvl_3_team_name,
        lvl_3_team_manager_employee_id,
        lvl_3_team_manager_name,
        
        lvl_4_team_id,
        lvl_4_team_code,
        lvl_4_team_name,
        lvl_4_team_manager_employee_id,
        lvl_4_team_manager_name,
        
        lvl_5_team_id,
        lvl_5_team_code,
        lvl_5_team_name,
        lvl_5_team_manager_employee_id,
        lvl_5_team_manager_name,
        
        lvl_6_team_id,
        lvl_6_team_code,
        lvl_6_team_name,
        lvl_6_team_manager_employee_id,
        lvl_6_team_manager_name,
        
        lvl_7_team_id,
        lvl_7_team_code,
        lvl_7_team_name,
        lvl_7_team_manager_employee_id,
        lvl_7_team_manager_name,
        
        lvl_8_team_id,
        lvl_8_team_code,
        lvl_8_team_name,
        lvl_8_team_manager_employee_id,
        lvl_8_team_manager_name,
        
        lvl_9_team_id,
        lvl_9_team_code,
        lvl_9_team_name,
        lvl_9_team_manager_employee_id,
        lvl_9_team_manager_name,
        
        lvl_10_team_id,
        lvl_10_team_code,
        lvl_10_team_name,
        lvl_10_team_manager_employee_id,
        lvl_10_team_manager_name
    FROM source
)

SELECT * FROM final

