{{ config({
    "alias": "gitlab_dotcom_ci_job_artifacts",
    "snowflake_warehouse": generate_warehouse_name('XL')
}) }}

WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_ci_job_artifacts_source') }}

)

SELECT *
FROM source
