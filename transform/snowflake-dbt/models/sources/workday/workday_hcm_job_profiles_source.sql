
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
select 
job_profile.JOB_PROFILE_CODE AS JOB_CODE,
job_profile.TITLE AS JOB_PROFILE,
job_family_job_profile.job_profile_id AS job_workday_id,
job_profile.MANAGEMENT_LEVEL,
job_profile.LEVEL AS JOB_LEVEL,
job_family.JOB_FAMILY_CODE,
job_profile.INACTIVE,
job_profile.EFFECTIVE_DATE
from job_profile
LEFT JOIN job_family_job_profile
ON job_profile.id=job_family_job_profile.job_profile_id
LEFT JOIN job_family
ON job_family_job_profile.JOB_FAMILY_ID=job_family.id)

SELECT * 
FROM final

