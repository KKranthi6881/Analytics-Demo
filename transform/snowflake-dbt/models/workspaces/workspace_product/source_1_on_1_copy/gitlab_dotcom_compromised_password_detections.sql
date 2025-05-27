WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_compromised_password_detections') }}

)

SELECT *
FROM source
