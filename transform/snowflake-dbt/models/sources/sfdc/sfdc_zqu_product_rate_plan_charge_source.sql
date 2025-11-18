{{ config(
    tags=["mnpi"]
) }}

WITH source AS (

  SELECT *
  FROM {{ source('salesforce', 'zqu_product_rate_plan_charge') }}

),

renamed AS (

  SELECT

    id::VARCHAR                                          AS zqu_product_rate_plan_charge_id,
    zqu__productrateplan__c::VARCHAR                     AS zqu_product_rate_plan_id,
    zqu__zuoraid__c::VARCHAR                             AS product_detail_id,
    product_rate_plan_id__c::VARCHAR                     AS product_rate_plan_id,
    name::VARCHAR                                        AS zqu_product_rate_plan_charge_name,
    zqu__description__c::VARCHAR                         AS zqu_product_rate_plan_charge_description,
    zqu__type__c::VARCHAR                                AS zqu_charge_type,
    zqu__specificbillingperiod__c::NUMBER                AS zqu_specific_billing_period,
    zqu__drawdownrate__c::FLOAT                          AS zqu_drawdown_rate,
    chargedelivery__c::VARCHAR                           AS charge_delivery,
    chargetier__c::VARCHAR                               AS charge_tier,
    chargedeployment__c::VARCHAR                         AS charge_deployment,

    -- metadata
    createdbyid::VARCHAR                                 AS created_by_id,
    createddate::TIMESTAMP                               AS created_at,
    isdeleted::BOOLEAN                                   AS is_deleted,
    lastmodifiedbyid::VARCHAR                            AS last_modified_by_id,
    lastmodifieddate::TIMESTAMP                          AS last_modified_at,
    _sdc_received_at::TIMESTAMP                          AS sdc_received_at,
    _sdc_extracted_at::TIMESTAMP                         AS sdc_extracted_at,
    _sdc_table_version::NUMBER                           AS sdc_table_version,
    _sdc_batched_at::TIMESTAMP                           AS sdc_batched_at,
    _sdc_sequence::NUMBER                                AS sdc_sequence,
    systemmodstamp::TIMESTAMP                            AS system_mod_stamp

  FROM source
)

SELECT *
FROM renamed
