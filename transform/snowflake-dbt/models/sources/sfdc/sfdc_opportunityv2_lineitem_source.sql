{{ config(
    tags=["mnpi", "six_hourly"]
) }}

WITH source AS (

  SELECT
    opportunity_line_item.*
  FROM {{ source('salesforce', 'opportunitylineitem') }} AS opportunity_line_item

),

renamed AS (
  
  SELECT 
    -- keys
    id                                     AS line_item_id,
    opportunityid::VARCHAR                 AS opportunity_id,
    name::VARCHAR                          AS opportunity_name,
    opportunity_product_id__c::VARCHAR     AS opportunity_product_id,
    createdbyid::VARCHAR                   AS created_by_id,

    -- date fields
    createddate::TIMESTAMP_TZ              AS created_date,
    servicedate::TIMESTAMP_TZ              AS service_date,
    deltamrrstartdate__c::TIMESTAMP_TZ     AS delta_mrr_start_date,
    deltatcbstartdate__c::TIMESTAMP_TZ     AS delta_cb_start_date,
    deltamrrenddate__c::TIMESTAMP_TZ       AS delta_mrr_end_date,
    rampintervalstartdate__c::TIMESTAMP_TZ AS ramp_interval_start_date,
    rampintervalenddate__c::TIMESTAMP_TZ   AS ramp_interval_end_date,
    deltatcbenddate__c::TIMESTAMP_TZ       AS delt_atcb_end_date,

    -- descriptors
    description::VARCHAR                   AS description,
    listprice::FLOAT                       AS list_price,
    pricebookentryid::VARCHAR              AS price_book_entry_id,
    product2id::VARCHAR                    AS product2_id,
    productcode::VARCHAR                   AS prodcut_code,
    product_code_from_products__c::VARCHAR AS product_code_from_products,
    product_name_from_products__c::VARCHAR AS product_name_from_products,
    quantity::FLOAT                        AS quantity,
    sortorder::NUMBER                      AS sort_order,
    ticket_group_numeric__c::FLOAT         AS ticket_group,
    totalprice::FLOAT                      AS total_price,
    unitprice::FLOAT                       AS unit_price,
    isramp__c::BOOLEAN                     AS is_ramp,
    delta_arr__c::FLOAT                    AS delta_arr,
    type__c::VARCHAR                       AS type,
    quote_rate_plan_charge__c::VARCHAR     AS quote_rate_plan_charge,
    quote_charge_summary__c::VARCHAR       AS quote_charge_summary,
    uniqueidentifier__c::VARCHAR           AS unique_identifier,
    annual_recurring_revenue__c::FLOAT     AS annual_recurring_revenue,
    uom__c::VARCHAR                        AS uom,
    deltamrr__c::FLOAT                     AS delta_mrr,
    charge_type__c::VARCHAR                AS chrage_type,
    product_rate_plan_charge__c::VARCHAR   AS product_rate_plan_charge,
    list_price__c::FLOAT                   AS list_price_custom, -- added "_custom" to avoid duplicate column name
    cea_product_type__c::VARCHAR           AS cea_product_type,
    delta_quantity__c::FLOAT               AS delta_quantity,
    discount__c::FLOAT                     AS discount,
    quoterampintervalname__c::VARCHAR      AS quote_ramp_interval_name,
    effective_price__c::FLOAT              AS effective_price,
    quote_subscription_type__c::VARCHAR    AS quote_subscription_type,
    included_units__c::FLOAT               AS included_units,
    next_interval__c::VARCHAR              AS next_interval,
    delta_tcb__c::FLOAT                    AS delta_tcb,
    quote__c::VARCHAR                      AS quote,
    quotemodel__c::VARCHAR                 AS quote_model,
    quote_rate_plan_name__c::VARCHAR       AS quote_rate_plan_name,

    -- metadata
    isdeleted::BOOLEAN                     AS is_deleted,
    lastmodifiedbyid::VARCHAR              AS last_modified_by_id,
    lastmodifieddate::TIMESTAMP_TZ         AS last_modified_date,
    lastreferenceddate::TIMESTAMP_TZ       AS last_referenced_date,
    lastvieweddate::TIMESTAMP_TZ           AS last_viewed_date,
    _sdc_batched_at::TIMESTAMP_TZ          AS sdc_batched_at_date,
    _sdc_extracted_at::TIMESTAMP_TZ        AS sdc_extracted_at_date,
    _sdc_received_at::TIMESTAMP_TZ         AS sdc_received_at_date,
    _sdc_sequence::NUMBER                  AS sdc_sequence,
    _sdc_table_version::NUMBER             AS sdc_table_version,
    systemmodstamp::TIMESTAMP_TZ           AS system_modified_date
  FROM source

)

SELECT *
FROM renamed
