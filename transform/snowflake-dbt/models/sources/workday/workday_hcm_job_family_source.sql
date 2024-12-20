WITH source AS (

  SELECT *
  FROM {{ source('workday_hcm','job_family') }}
  WHERE NOT _fivetran_deleted

),

final AS (

  SELECT
    id::VARCHAR,
    summary::VARCHAR,
    IFF(inactive::BOOLEAN = 0, TRUE, FALSE) AS is_job_family_active,
    effective_date::DATE,
    job_family_code::VARCHAR
  FROM source

)

SELECT *
FROM final
