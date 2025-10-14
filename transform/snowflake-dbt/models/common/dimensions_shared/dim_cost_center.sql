WITH source AS (

    SELECT *
    FROM {{ ref('prep_cost_center') }}

),

final AS (

    SELECT
        -- Primary key
        department_id,
        
        -- Cost center attributes
        department_id_type,
        department,
        division,
        cost_center,
        is_department_active,
        modified_department,
        modified_division,
        is_quota_carrying
    FROM source
)

SELECT * 
FROM final