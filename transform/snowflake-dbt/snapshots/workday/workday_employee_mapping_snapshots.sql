{% snapshot workday_employee_mapping_snapshots %}

    {{
        config(
          unique_key='employee_id',
          strategy='timestamp',
          updated_at='_fivetran_synced'
        )
    }}
    
    SELECT * /*EXCLUDE(greenhouse_candidate_id),
    REGEXP_REPLACE (greenhouse_candidate_id, '^[A-Za-z]-', '') AS greenhouse_candidate_id */
    FROM {{ source('workday','employee_mapping') }}
    /* 
    greenhouse_candidate_id can erroneously and temporally contain text values,
    such as P-130030639002 causing the snapshot to fail on merging due to data type conflicts
    */

    /*  greenhouse_candidate_id can also contain values such as 'A-234567' for manual hires, which needs to be converted to '234567'
    */
    
{% endsnapshot %}