{{ simple_cte([
    ('source', 'zendesk_fivetran_user_source')
]) }},

final AS (

  SELECT

      --ids
    user_id           AS dim_support_user_id,
    default_group_id  AS dim_support_group_id,
    organization_id   AS dim_support_organization_id,

    -- fields
    custom_role_id,
    user_role,
    email -- note that this has been hashed        

  FROM source

)

SELECT *
FROM final