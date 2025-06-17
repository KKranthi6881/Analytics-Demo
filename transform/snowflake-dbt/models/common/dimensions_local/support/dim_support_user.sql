{{ simple_cte([
    ('source', 'prep_support_user')
]) }},

final AS (

    SELECT
        --IDs
      user_id,
      custom_role_id,
      default_group_id,
      organization_id
    FROM source

)

SELECT *
FROM final