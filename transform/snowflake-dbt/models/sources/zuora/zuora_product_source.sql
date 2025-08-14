WITH source AS (

    SELECT *
    FROM {{ source('zuora', 'product') }}

), renamed AS (

    SELECT
      --Primary Keys
      id::VARCHAR                       AS product_id,

      --Info
      name::VARCHAR                     AS product_name,
      sku::VARCHAR                      AS sku,
      description::VARCHAR              AS product_description,
      category::VARCHAR                 AS category,
      producttier__c::VARCHAR           AS product_tier,
      productdelivery__c::VARCHAR       AS product_delivery_type,
      productdeployment__c::VARCHAR     AS product_deployment_type,
      updatedbyid::VARCHAR              AS updated_by_id,
      updateddate::TIMESTAMP_TZ         AS updated_date,
      deleted                           AS is_deleted,
      effectivestartdate                AS effective_start_date,
      effectiveenddate                  AS effective_end_date

    FROM source
    -- Exclude SKU-00000082 (Special one time charge for migration - USD) due to negative billing price (-$10)
    -- This SKU was created for Zuora invoice settlement migration and will be deactivated after use
    -- See issue #24712: https://gitlab.com/gitlab-data/analytics/-/issues/24712
    WHERE product_id != '8a12826b97f367c30198097ff1825961'

)

SELECT *
FROM renamed
