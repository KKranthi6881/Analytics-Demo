WITH org_history AS (

  SELECT *
  FROM {{ ref('fct_team_member_org_history') }}

),

job_history AS (

  SELECT *
  FROM {{ ref('fct_team_member_job_history') }}

),

team_member_history AS (

  SELECT *
  FROM {{ ref('fct_team_member_history') }}

),

team_member AS (

  SELECT
    dim_team_member_sk,
    employee_id,
    nationality,
    ethnicity,
    first_name,
    last_name,
    first_name || ' ' || last_name AS full_name,
    gender,
    work_email,
    date_of_birth,
    age_calculated,
    age_cohort,
    gitlab_username,
    team_id,
    country,
    region,
    region_modified,
    gender_region,
    ethnicity_region,
    urg_group,
    urg_region,
    hire_date,
    employee_type,
    termination_date,
    is_current_team_member,
    is_rehire,
    valid_from,
    valid_to
  FROM {{ ref('dim_team_member') }}

),

team_member_position AS (

  SELECT
    dim_team_member_sk                                     AS dim_team_member_sk,
    dim_team_sk                                            AS dim_team_sk,
    employee_id                                            AS employee_id,
    COALESCE(team_id, 'Unknown Team ID')                   AS team_id,
    manager                                                AS manager,
    COALESCE(suporg, 'Unknown Supervisory Organization')   AS suporg,
    COALESCE(job_code, 'Unknown Job Code')                 AS job_code,
    position                                               AS position,
    COALESCE(job_family, 'Unknown Job Family')             AS job_family,
    job_specialty_single                                   AS job_specialty_single,
    job_specialty_multi                                    AS job_specialty_multi,
    COALESCE(management_level, 'Unknown Management Level') AS management_level,
    COALESCE(job_grade, 'Unknown Job Grade')               AS job_grade,
    department                                             AS department,
    division                                               AS division,
    entity                                                 AS entity,
    valid_from                                             AS valid_from,
    valid_to                                               AS valid_to
  FROM {{ ref('fct_team_member_position') }}


),

unioned_dates AS (

  SELECT
    employee_id,
    valid_from
  FROM org_history  

  UNION

  SELECT
    employee_id,
    valid_from
  FROM job_history  
    
  UNION

  SELECT
    employee_id,
    valid_from
  FROM team_member

  UNION

  SELECT
    employee_id,
    valid_from
  FROM team_member_position

  UNION

  SELECT DISTINCT
    employee_id,
    term_date
  FROM team_member_history  
  WHERE term_date IS NOT NULL

),

date_range AS (

  SELECT
    employee_id,
    valid_from,
    LEAD(valid_from, 1, {{ var('tomorrow') }}) OVER (PARTITION BY employee_id ORDER BY valid_from)  AS valid_to,
    IFF(valid_to = {{ var('tomorrow') }}, TRUE, FALSE)                                              AS is_current
  FROM unioned_dates

),

final AS (

  SELECT

    -- Surrogate keys
    team_member_history.dim_team_member_sk,
    {{ dbt_utils.generate_surrogate_key(['team_member.team_id']) }}                                 AS dim_team_sk,

    --Natural keys
    team_member_history.employee_id,

    --Team member info
    team_member.nationality,
    team_member.ethnicity,
    team_member.first_name,
    team_member.last_name,
    team_member.full_name,
    team_member.gender,
    team_member.work_email,
    team_member.date_of_birth,
    team_member.age_calculated                                                                      AS age,
    team_member.age_cohort,
    org_history.cost_center,
    team_member.gitlab_username,
    team_member.country,
    team_member.region,
    team_member.region_modified,
    team_member.gender_region,
    team_member.ethnicity_region,
    team_member.urg_group,
    team_member.urg_region,
    team_member_history.hire_date,
    org_history.employee_type,
    IFF(team_member_history.term_date = date_range.valid_from,team_member_history.term_date, NULL)  AS termination_date,
    IFF(team_member_history.term_date = date_range.valid_from,FALSE, TRUE)                          AS is_current_team_member,
    IFF(team_member_history.hire_rank_asc = 1,FALSE,TRUE)                                           AS is_rehire,
    team_member.team_id,
    team_member_position.manager                                                                    AS team_manager_name,
    org_history.department_id,
    org_history.department,
    org_history.division,
    team_member_position.suporg,
    job_history.job_code,
    job_history.business_title                                                                      AS position,
    job_history.job_family,
    job_history.job_specialty_single,
    job_history.job_specialty_multi,
    job_history.job_role                                                                            AS management_level,
    job_history.job_grade,
    org_history.entity,
    date_range.valid_from,
    date_range.valid_to,
    date_range.is_current
  FROM date_range
  INNER JOIN team_member_history
    ON date_range.employee_id = team_member_history.employee_id
      AND date_range.valid_from >= team_member_history.hire_date
      AND date_range.valid_from <= team_member_history.last_date
  LEFT JOIN team_member
    ON date_range.employee_id = team_member.employee_id
        AND NOT (
            team_member.valid_to <= date_range.valid_from
              OR team_member.valid_from >= date_range.valid_to
              )
  LEFT JOIN org_history
    ON date_range.employee_id = org_history.employee_id
    AND NOT(
        date_range.valid_from >= DATEADD('day', 1, org_history.valid_to)
        OR date_range.valid_to <= org_history.valid_from
        )        
  LEFT JOIN job_history
    ON date_range.employee_id = job_history.employee_id
    AND NOT(
        date_range.valid_from >= DATEADD('day', 1, job_history.valid_to)
        OR date_range.valid_to <= job_history.valid_from
        )      
  LEFT JOIN team_member_position
    ON date_range.employee_id = team_member_position.employee_id
      AND NOT (
        date_range.valid_from >= team_member_position.valid_to
        OR date_range.valid_to <= team_member_position.valid_from
        )

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@lisvinueza",
    updated_by="@rakhireddy",
    created_date="2023-07-06",
    updated_date="2024-07-03"
) }}
