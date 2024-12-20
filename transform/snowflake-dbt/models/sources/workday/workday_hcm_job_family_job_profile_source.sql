WITH source AS (

  SELECT *
  FROM {{ source('workday_hcm','job_family_job_profile') }}
  WHERE NOT _fivetran_deleted

),

final AS (

  SELECT
    job_profile_id::VARCHAR,
    job_family_id::VARCHAR
  FROM source

)

SELECT *
FROM final
