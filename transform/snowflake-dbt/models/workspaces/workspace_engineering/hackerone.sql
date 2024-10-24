WITH source AS (

    SELECT *
    FROM {{ ref('hackerone_source') }}

), base AS (

    SELECT 
        id,
        state,
        created_at,
        bounties_array,
        bounties_array[0].attributes.amount::number AS amount,
        bounties_array[0].attributes.created_at::timestamp AS attributes_created_at,
        uploaded_at
    FROM source

)

SELECT *
FROM base