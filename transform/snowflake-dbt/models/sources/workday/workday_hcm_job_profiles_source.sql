WITH job_profile AS (

  SELECT *
  FROM {{ source('workday_hcm','job_profile') }}
  WHERE NOT _fivetran_deleted


),

job_family_job_profile AS (

  SELECT *
  FROM {{ source('workday_hcm','job_family_job_profile') }}
  WHERE NOT _fivetran_deleted

),

job_family AS (

  SELECT *
  FROM {{ source('workday_hcm','job_family') }}
  WHERE NOT _fivetran_deleted

),

final AS (
  SELECT
    job_profile.job_profile_code          AS job_code,
    job_profile.title                     AS job_profile,
    job_family_job_profile.job_profile_id AS job_workday_id,
    job_profile.management_level          AS management_level,
    job_profile.level                     AS job_level,
    job_family.job_family_code            AS job_family,
    job_profile.inactive                  AS is_job_profile_inactive,
    job_profile.effective_date            AS report_effective_date
  FROM job_profile
  LEFT JOIN job_family_job_profile
    ON job_profile.id = job_family_job_profile.job_profile_id
  LEFT JOIN job_family
    ON job_family_job_profile.job_family_id = job_family.id
)

SELECT *
FROM final
