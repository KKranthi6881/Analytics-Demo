WITH source AS (

    SELECT *
    FROM {{ source('zuora', 'product_rate_plan_charge') }}

), renamed AS (

    SELECT 
      id                    AS product_rate_plan_charge_id,
      productrateplanid     AS product_rate_plan_id,
      name                  AS product_rate_plan_charge_name,
      isseat__c             AS is_seat,
      chargetype            AS charge_type,
      chargedelivery__c     AS charge_delivery,
      chargedeployment__c   AS charge_deployment,
      chargetier__c         AS charge_tier
    FROM source
    
)

SELECT *
FROM renamed