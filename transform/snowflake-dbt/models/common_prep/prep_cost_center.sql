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
    SELECT DISTINCT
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
        old_dpt_name, 
        old_dpt_id, 
        new_dpt_name, 
        new_dpt_id
    FROM (
        VALUES   
            ('MM', '53b100f5bdf301016cc2d68f21d20000', 'Commercial Sales', '53b100f5bdf301016cc2c2b3e9620002'),
            ('SMB', '53b100f5bdf301016cc2eb9fb2350003', 'Commercial Sales', '53b100f5bdf301016cc2c2b3e9620002'),
            ('SMB', '53b100f5bdf301016cc2ec39908e0002', 'Commercial Sales', '53b100f5bdf301016cc2c2b3e9620002'),
            ('eCommerce', '53b100f5bdf301016cc2f23cde830003', 'Commercial Sales', '53b100f5bdf301016cc2c2b3e9620002'),
            ('CSM', 'd6add45c2d0c10017fc125e5d5210000', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('Consulting Delivery', '53b100f5bdf301016cc2c51c0abd0000', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('Consulting Delivery', '53b100f5bdf301016cc2c481f2250000', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('Education Delivery', '53b100f5bdf301016cc2cd8882890002', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('Education Services', '53b100f5bdf301016cc2ce22874d0000', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('Practice Management', '53b100f5bdf301016cc2e6cf06690002', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('SA', '53b100f5bdf301016cc2eb05520a0004', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('TAM', '53b100f5bdf301016cc2eea219910003', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('TAM', '53b100f5bdf301016cc2ef3c24670002', 'Customer Success', '53b100f5bdf301016cc2c81e2e4e0000'),
            ('ENTR', '53b100f5bdf301016cc2ccee7ca70002', 'Enterprise Sales', '53b100f5bdf301016cc2d08a292d0000'),
            ('PubSec', '53b100f5bdf301016cc2e9d1261e0001', 'Enterprise Sales', '53b100f5bdf301016cc2d08a292d0000'),
            ('Development', '53b100f5bdf301016cc2ca8623790000', 'DevOps Enginering', '53b100f5bdf301016cc2ca8623790004'),
            ('Partner Marketing', '53b100f5bdf301016cc2e465d6970001', 'Regional Marketing', '53b100f5bdf301016cc2d1246a8d0000'),
            ('Account Based Marketing', '53b100f5bdf301016cc2ba46be660000', 'Digital Marketing', '53b100f5bdf301016cc2cc5496b80002'),
            ('Campaigns', '53b100f5bdf301016cc2c0e594dd0003', 'Digital Marketing', '53b100f5bdf301016cc2cc5496b80002'),
            ('Search Marketing', '53b100f5bdf301016cc2ed6db6820003', 'Digital Marketing', '53b100f5bdf301016cc2cc5496b80002'),
            ('Enterprise Data', 'b54e8cee5753100156ea6d7a8b3b0000', 'Data', '53b100f5bdf301016cc2c9ec1b000000'),
            ('Legal', '53b100f5bdf301016cc2d5f511660000', 'Legal', '53b100f5bdf301016cc2d55af0cd0000'),
            ('Enablement', '53b100f5bdf301016cc2cebc7daa0002', 'Field Operations', '53b100f5bdf301016cc2d1be6b9e0000'),
            ('Field Ops - Child', '53b100f5bdf301016cc2d25872180001', 'Field Operations', '53b100f5bdf301016cc2d1be6b9e0000'),
            ('Business Development', 'db01e6ae90744aebba2ed0faefb8ceed', 'Business Development and Strategic Partnerships', '055e7e44458210011a235831615d0000'),
            ('Strategic Partnerships', 'e660f2ae8e82d43d756304a524761749', 'Business Development and Strategic Partnerships', '055e7e44458210011a235831615d0000')
    ) AS dpt_map (old_dpt_name, old_dpt_id, new_dpt_name, new_dpt_id)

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
            ELSE 'N'
        END                                                           AS is_quota_carrying
    FROM all_cost_centers
    -- Use mapping to create modified_department and modified_division
    LEFT JOIN department_map 
        ON all_cost_centers.department_id = department_map.old_dpt_id
    LEFT JOIN workday_cost_centers 
        ON department_map.new_dpt_id = workday_cost_centers.department_reference_id

)

SELECT *
FROM final
