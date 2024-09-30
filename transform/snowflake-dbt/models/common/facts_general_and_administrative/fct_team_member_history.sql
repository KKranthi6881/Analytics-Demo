WITH prep_team_member_history AS (
  SELECT *
  FROM {{ ref('prep_team_member_history') }}
),

final AS (

  SELECT
    dim_team_member_sk,
    employee_id,
    hire_rank_asc,
    CASE
      WHEN employee_id = '11595'
        AND hire_rank_asc = 1
        THEN '2020-09-10'
      WHEN employee_id = '10718'
        AND hire_rank_asc = 2
        THEN '2021-02-15'
      ELSE hired_date
    END              AS hired_date,
    termination_date AS term_date,
    term_rank_asc,
    last_date

  FROM prep_team_member_history

)

{{ dbt_audit(
    cte_ref='final',
    created_by='@rakhireddy',
    updated_by='@rakhireddy',
    created_date='2024-08-14',
    updated_date='2024-09-30',
) }}
