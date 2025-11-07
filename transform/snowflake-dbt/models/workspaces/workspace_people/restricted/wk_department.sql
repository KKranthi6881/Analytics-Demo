WITH lkup_div AS (

    -- Create a lookup table for divisions with department information
    SELECT DISTINCT
        CASE
            WHEN division = 'Legal'
                THEN 'LACA'
            ELSE division
        END                                                           AS division,
        cost_center,
        department,
        SPLIT_PART(department, ' (inactive)', 1)                      AS department_split,
        MIN(date_actual)                                              AS range_start,
        MAX(date_actual)                                              AS range_end,
        CASE
            WHEN MAX(date_actual) = CURRENT_DATE 
                THEN 'Y'
            ELSE 'N'
        END                                                           AS is_active,
        ROW_NUMBER() OVER (
            PARTITION BY department 
            ORDER BY range_end DESC, range_start DESC, cost_center ASC) AS dept_rank
    FROM {{ ref('employee_directory_analysis') }}
    WHERE department IS NOT NULL
        AND date_actual <= CURRENT_DATE
    GROUP BY 1, 2, 3, 4

)
  
SELECT 
    division,
    CASE
        WHEN department_split = 'Sales Development'
            THEN 'Sales Development'
        WHEN department_split = 'Meltano'
            THEN 'Engineering'
        WHEN department_split = 'UX'
            THEN 'Product'
        WHEN department_split IN ('Enterprise Data', 'Enterprise Applications')
            THEN 'CIO' 
        WHEN department_split = 'Security'
            THEN 'Security'
        WHEN department_split = 'Product'
            THEN 'Product' 
        ELSE division
    END                                                               AS modified_division,
    cost_center,
    department,
    CASE
        WHEN department_split IN ('eCommerce', 'MM', 'SMB')
            THEN 'Commercial Sales'
        WHEN department_split IN ('Channel-Indirect', 'Channel-Program')
            THEN 'Channel'
        WHEN department_split IN ('Consulting Delivery', 'Education Delivery', 
                                 'Education Services', 'Practice Management', 
                                 'SA', 'TAM', 'CSM')
            THEN 'Customer Success'
        WHEN department_split IN ('ENTR', 'PubSec')
            THEN 'Enterprise Sales'
        WHEN department_split IN ('Enablement', 'Field Ops - Child')
            THEN 'Field Operations'
        WHEN department_split = 'Development'
            THEN 'DevOps Engineering' 
        WHEN department_split = 'Quality'
            THEN 'Internal Infrastructure'
        WHEN department_split = 'Infrastructure'
            THEN 'Platforms Engineering'
        WHEN department_split = 'Incubation Engineering'
            THEN 'Sec Engineering'
        WHEN department_split = 'Assigned Support Engineer'
            THEN 'ASE'
        WHEN department_split = 'Product Management'
            THEN 'Office of CPO'
        WHEN department_split = 'Product Monetization'
            THEN 'Monetization & Analytics'
        WHEN department_split = 'UX'
            THEN 'UX Research'
        WHEN department_split = 'Marketing Strategy and Analytics'
            THEN 'Marketing Analytics'  
        WHEN department_split = 'Security'
            THEN 'Office of CISO'
        WHEN department_split IN ('Field Marketing', 'Partner Marketing')
            THEN 'Regional Marketing'
        WHEN department_split IN ('Account Based Marketing', 'Campaigns', 'Search Marketing')
            THEN 'Digital Marketing'
        WHEN department_split IN ('Enterprise Data')
            THEN 'Data'
        WHEN department_split = 'Community Relations'
            THEN 'Developer Relations'
        WHEN department_split = 'Accounting'
            THEN 'Accounting Operations'
        WHEN department_split = 'Finance'
            THEN 'FP&A'      
        ELSE department_split
    END                                                               AS modified_department,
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
    END                                                               AS is_quota_carrying,
    is_active,
    CURRENT_TIMESTAMP                                                 AS last_updated
FROM lkup_div 
WHERE dept_rank = 1
ORDER BY 
    division ASC, 
    cost_center ASC, 
    department ASC
