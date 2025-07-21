SELECT *
FROM {{ ref('mart_crm_opportunity') }}
WHERE new_logo_count != 0