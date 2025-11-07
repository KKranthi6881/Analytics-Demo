WITH org_history AS (

    -- Used for legacy cost centers prior to Workday
    SELECT *
    FROM {{ ref('prep_team_member_org_history') }}

),

workday_cost_centers AS (
    
    -- Current cost center data from Workday
    SELECT *
    FROM {{ ref('workday_hcm_cost_center_source') }}

),

legacy_cost_centers AS (

    -- Pull latest details for legacy departments
    SELECT
        department_id,
        department_id_type,
        department,
        division,
        COALESCE(cost_center, division)                               AS cost_center,
        FALSE                                                         AS is_department_active
    FROM org_history
    WHERE department_id_type = 'legacy'
        AND department IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY department_id 
        ORDER BY valid_to DESC, COALESCE(cost_center, '') DESC) = 1

),

all_cost_centers AS (

    -- Combine legacy cost centers and current workday cost centers
    SELECT *
    FROM legacy_cost_centers

    UNION ALL

    SELECT
        department_reference_id,
        'workday'                                                     AS department_id_type,
        department_name,
        division,
        cost_center,
        is_department_active
    FROM workday_cost_centers

),

department_map AS (

    -- Create mapping for departments that have been renamed or combined
    SELECT  
      TRIM(old_department_name)                                       AS old_department_name,
      TRIM(old_department_id)                                         AS old_department_id,
      TRIM(new_department_name)                                       AS new_department_name,
      TRIM(new_department_id)                                         AS new_department_id
    FROM {{ref ('department_id_mapping')}}

),

final AS (

    SELECT 
        all_cost_centers.*,
        CASE
            WHEN all_cost_centers.department IN ('Channel-Indirect', 'Channel-Program') 
                THEN 'Channel'
            ELSE COALESCE(workday_cost_centers.department_name, all_cost_centers.department)
        END                                                           AS modified_department,
        CASE
            WHEN modified_department = 'Sales Development' 
                THEN 'Sales Development'
            WHEN modified_department = 'Meltano Department' 
                THEN 'Engineering'
            WHEN modified_department = 'Product' 
                THEN 'Product'
            WHEN all_cost_centers.division = 'Legal'
                THEN 'LACA'
            ELSE COALESCE(workday_cost_centers.division, all_cost_centers.division) 
        END                                                           AS modified_division,
        CASE
            WHEN modified_department IN ('Commercial Sales', 'Enterprise Sales', 
                                        'PubSec - FED', 'PubSec - SLED') 
                THEN 'Y'
            WHEN modified_department ILIKE '%- Commercial' 
                THEN 'Y'
            WHEN modified_department ILIKE '%- Enterprise'
                THEN 'Y'
            WHEN modified_department ILIKE 'Direct Sales -%'
                THEN 'Y'
            WHEN modified_department ILIKE 'Global Digital -%'
                THEN 'Y'
            WHEN modified_department ILIKE 'New Business %'
                THEN 'Y'     
            ELSE 'N'
        END                                                           AS is_quota_carrying
    FROM all_cost_centers
    -- Use mapping to create modified_department and modified_division
    LEFT JOIN department_map 
        ON all_cost_centers.department_id = department_map.old_department_id
    LEFT JOIN workday_cost_centers 
        ON department_map.new_department_id = workday_cost_centers.department_reference_id

)

SELECT *
FROM final
