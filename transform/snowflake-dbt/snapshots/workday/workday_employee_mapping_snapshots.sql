{% snapshot workday_employee_mapping_snapshots %}

    {{
        config(
          unique_key='employee_id',
          strategy='timestamp',
          updated_at='_fivetran_synced'
        )
    }}
    
    SELECT 
    employee_id::VARCHAR AS employee_id,
    nationality::VARCHAR AS nationality,
    employment_history_status::VARCHAR AS employment_history_status,
    employee_status_date::DATE AS employee_status_date,
    cost_center::VARCHAR AS cost_center,
    last_name::VARCHAR AS last_name,
    first_name::VARCHAR AS first_name,
    region::VARCHAR AS region,
    sales_geo_differential::VARCHAR AS sales_geo_differential,
    locality::VARCHAR AS locality,
    gitlab_username::VARCHAR AS gitlab_username,
    hire_date::DATE AS hire_date,
    country::VARCHAR AS country,
    gender::VARCHAR AS gender,
    job_role::VARCHAR AS job_role,
    date_of_birth::DATE AS date_of_birth,
    job_grade::FLOAT AS job_grade,
    pay_frequency::FLOAT AS pay_frequency,
    age::NUMBER AS age,
    _fivetran_deleted::BOOLEAN AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP AS _fivetran_synced,
    jobtitle_speciality_multi_select::VARCHAR AS jobtitle_speciality_multi_select,
    jobtitle_speciality_single_select::VARCHAR AS jobtitle_speciality_single_select,
    ethnicity::VARCHAR AS ethnicity,
    gender_dropdown::VARCHAR AS gender_dropdown,
    termination_date::DATE AS termination_date,
    REGEXP_REPLACE (greenhouse_candidate_id, '^[A-Za-z]-', '') AS greenhouse_candidate_id */
    FROM {{ source('workday','employee_mapping') }}
    /* 
    greenhouse_candidate_id can erroneously and temporally contain text values,
    such as P-130030639002 causing the snapshot to fail on merging due to data type conflicts
    */

    /*  greenhouse_candidate_id can also contain values such as 'A-234567' for manual hires, which needs to be converted to '234567'
    */
    
{% endsnapshot %}