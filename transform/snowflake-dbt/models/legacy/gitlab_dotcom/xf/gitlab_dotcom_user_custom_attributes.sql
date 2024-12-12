{{ config(
    warehouse = 'lab_transforming_xl'
) }}

WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_user_custom_attributes_source') }}

)

SELECT *
FROM source
