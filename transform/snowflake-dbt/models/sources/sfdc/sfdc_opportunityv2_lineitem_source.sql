{{ config(
    tags=["mnpi", "six_hourly"]
) }}

WITH source AS (

  SELECT
    opportunity.*
    
  FROM {{ source('salesforce', 'opportunitylineitem') }} AS opportunity

),

renamed AS (

  
  SELECT 
    -- keys
    id                                  AS line_item_id,
    opportunityid::VARCHAR              AS opportunity_id,
    name::VARCHAR                       AS opportunity_name,
    opportunity_product_id__c::VARCHAR  AS opportunity_product_id,
    createdbyid::VARCHAR AS created_by_id,
    
    -- date fields




    createddate::TIMESTAMP_TZ,
    description::VARCHAR ,
    isdeleted::BOOLEAN,
    lastmodifiedbyid::VARCHAR ,
    lastmodifieddate::TIMESTAMP_TZ  ,
    lastreferenceddate::TIMESTAMP_TZ  ,
    lastvieweddate::TIMESTAMP_TZ  ,
    listprice::FLOAT,
    pricebookentryid::VARCHAR ,
    product2id::VARCHAR ,
    productcode::VARCHAR ,
    product_code_from_products__c ::VARCHAR ,
    product_name_from_products__c::VARCHAR ,
    quantity::FLOAT,
    servicedate::TIMESTAMP_TZ  ,
    sortorder::NUMBER,
    systemmodstamp::TIMESTAMP_TZ  ,
    ticket_group_numeric__c::FLOAT,
    totalprice::FLOAT,
    unitprice::FLOAT,
    _sdc_batched_at::TIMESTAMP_TZ  ,
    _sdc_extracted_at::TIMESTAMP_TZ  ,
    _sdc_received_at::TIMESTAMP_TZ  ,
    _sdc_sequence::NUMBER,
    _sdc_table_version::NUMBER,
    isramp__c::BOOLEAN,
    delta_arr__c::FLOAT,
    deltamrrstartdate__c::TIMESTAMP_TZ  ,
    deltatcbstartdate__c::TIMESTAMP_TZ  ,
    type__c::VARCHAR ,
    quote_rate_plan_charge__c::VARCHAR ,
    quote_charge_summary__c::VARCHAR ,
    uniqueidentifier__c::VARCHAR ,
    annual_recurring_revenue__c::FLOAT,
    deltamrrenddate__c::TIMESTAMP_TZ  ,
    uom__c varchar(16777216),
    deltatcbenddate__c::TIMESTAMP_TZ  ,
    deltamrr__c::FLOAT,
    charge_type__c::VARCHAR ,
    product_rate_plan_charge__c::VARCHAR ,
    list_price__c::FLOAT,
    rampintervalenddate__c::TIMESTAMP_TZ  ,
    cea_product_type__c::VARCHAR ,
    delta_quantity__c::FLOAT,
    discount__c::FLOAT,
    quoterampintervalname__c::VARCHAR ,
    effective_price__c::FLOAT,
    quote_subscription_type__c::VARCHAR ,
    included_units__c::FLOAT,
    next_interval__c::VARCHAR ,
    delta_tcb__c::FLOAT,
    rampintervalstartdate__c::TIMESTAMP_TZ  ,
    quote__c::VARCHAR ,
    quotemodel__c::VARCHAR ,
    quote_rate_plan_name__c::VARCHAR ,    

  FROM source
)

SELECT *
FROM renamed
limit 10