 WITH source AS(
 SELECT *
  FROM {{ source('coupa_sandbox', 'order_header') }}
  WHERE NOT _fivetran_deleted --means it was deleted in source system and fivetran can't see it anymore


),

renamed AS (

  SELECT
    po_number::INT     AS po_number,
    supplier_id::INT       AS supplier_id,
    status::VARCHAR       AS po_status,
    
  FROM source

)

SELECT *
FROM renamed
