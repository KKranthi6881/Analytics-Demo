{{ simple_cte([
    ('source', 'prep_support_user')
]) }},

final AS (

    SELECT
        --IDs
      dim_support_user_id,
      custom_role_id,
      dim_support_group_id,
      dim_support_organization_id
    FROM source

)

SELECT *
FROM final