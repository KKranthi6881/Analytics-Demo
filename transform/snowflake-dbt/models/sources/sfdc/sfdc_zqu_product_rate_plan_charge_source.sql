{{ config(
    tags=["mnpi"]
) }}

with source AS (

    SELECT *
    FROM {{ source('salesforce', 'zqu_product_rate_plan_charge') }}

), renamed AS (

    SELECT

      -- ids
      id::VARCHAR                                           AS zqu_product_rate_plan_charge_id,
      zqu__productrateplan__c::VARCHAR                      AS zqu_product_rate_plan_id,
      zqu__zuoraid__c::VARCHAR                              AS zqu_zuora_id,
      product_rate_plan_id__c::VARCHAR                      AS product_rate_plan_id,
      ownerid::VARCHAR                                      AS owner_id,
      zqu__entityid__c::VARCHAR                             AS zqu_entity_id,

      -- info
      name::VARCHAR                                         AS zqu_product_rate_plan_charge_name,
      zqu__productrateplanchargename__c::VARCHAR            AS zqu_product_rate_plan_charge_name_alt,
      zqu__productrateplanchargefullname__c::VARCHAR        AS zqu_product_rate_plan_charge_full_name,
      zqu__description__c::VARCHAR                          AS zqu_product_rate_plan_charge_description,
      category__c::VARCHAR                                  AS category,
      zqu__type__c::VARCHAR                                 AS zqu_charge_type,
      zqu__model__c::VARCHAR                                AS zqu_charge_model,
      
      -- pricing and billing
      zqu__listprice__c::FLOAT                              AS zqu_list_price,
      zqu__listpricebase__c::VARCHAR                        AS zqu_list_price_base,
      zqu__defaultquantity__c::FLOAT                        AS zqu_default_quantity,
      zqu__uom__c::VARCHAR                                  AS zqu_unit_of_measure,
      zqu__zunitofmeasure__c::VARCHAR                       AS zqu_zuora_unit_of_measure,
      zqu__zuom_id__c::VARCHAR                              AS zqu_zuora_uom_id,
      
      -- billing configuration
      zqu__billcycletype__c::VARCHAR                        AS zqu_bill_cycle_type,
      zqu__billcycleday__c::NUMBER                          AS zqu_bill_cycle_day,
      zqu__billingperiodalignment__c::VARCHAR               AS zqu_billing_period_alignment,
      zqu__billingtiming__c::VARCHAR                        AS zqu_billing_timing,
      zqu__recurringperiod__c::VARCHAR                      AS zqu_recurring_period,
      zqu__specificbillingperiod__c::NUMBER                 AS zqu_specific_billing_period,
      
      -- pricing options
      zqu__pricechangeoption__c::VARCHAR                    AS zqu_price_change_option,
      zqu__priceincreasepercentage__c::FLOAT                AS zqu_price_increase_percentage,
      zqu__usetenantdefaultforpricechange__c::BOOLEAN       AS zqu_use_tenant_default_for_price_change,
      
      -- discount configuration
      zqu__discount_level__c::VARCHAR                       AS zqu_discount_level,
      zqu__discount_apply_type__c::VARCHAR                  AS zqu_discount_apply_type,
      zqu__apply_discount_to_one_time_charges__c::BOOLEAN   AS zqu_apply_discount_to_one_time_charges,
      zqu__apply_discount_to_recurring_charges__c::BOOLEAN  AS zqu_apply_discount_to_recurring_charges,
      zqu__apply_discount_to_usage_charges__c::BOOLEAN      AS zqu_apply_discount_to_usage_charges,
      
      -- usage and overage
      zqu__includedunits__c::FLOAT                          AS zqu_included_units,
      zqu__overagecalculationoption__c::VARCHAR             AS zqu_overage_calculation_option,
      zqu__overageunusedunitscreditoption__c::VARCHAR       AS zqu_overage_unused_units_credit_option,
      zqu__usagerecordratingoption__c::VARCHAR              AS zqu_usage_record_rating_option,
      zqu__ratinggroup__c::VARCHAR                          AS zqu_rating_group,
      
      -- period and term configuration
      zqu__enddatecondition__c::VARCHAR                     AS zqu_end_date_condition,
      zqu__numberofperiod__c::NUMBER                        AS zqu_number_of_periods,
      zqu__upto_how_many_periods__c::NUMBER                 AS zqu_up_to_how_many_periods,
      zqu__uptoperiodstype__c::VARCHAR                      AS zqu_up_to_periods_type,
      zqu__triggerevent__c::VARCHAR                         AS zqu_trigger_event,
      
      -- prepaid and rollover
      zqu__isprepaid__c::BOOLEAN                            AS zqu_is_prepaid,
      zqu__prepaymentperiods__c::NUMBER                     AS zqu_prepayment_periods,
      zqu__drawdownrate__c::FLOAT                           AS zqu_drawdown_rate,
      zqu__isrollover__c::BOOLEAN                           AS zqu_is_rollover,
      zqu__isstacked__c::BOOLEAN                            AS zqu_is_stacked,
      zqu__rolloverperiod__c::VARCHAR                       AS zqu_rollover_period,
      zqu__rolloverperiodlength__c::NUMBER                  AS zqu_rollover_period_length,
      zqu__rolloverapplyoption__c::VARCHAR                  AS zqu_rollover_apply_option,
      
      -- accounting and revenue recognition
      zqu__accountingcode__c::VARCHAR                       AS zqu_accounting_code,
      zqu__accountingcode2__c::VARCHAR                      AS zqu_accounting_code_2,
      zqu__usediscountspecificaccountingcode__c::BOOLEAN    AS zqu_use_discount_specific_accounting_code,
      zqu__deferredrevenueaccount__c::VARCHAR               AS zqu_deferred_revenue_account,
      zqu__recognizedrevenueaccount__c::VARCHAR             AS zqu_recognized_revenue_account,
      zqu__revenuerecognitionrulename__c::VARCHAR           AS zqu_revenue_recognition_rule_name,
      zqu__recognize_revenue_without_deferral__c::BOOLEAN   AS zqu_recognize_revenue_without_deferral,
      
      -- tax configuration
      zqu__taxable__c::BOOLEAN                              AS zqu_taxable,
      zqu__taxcode__c::VARCHAR                              AS zqu_tax_code,
      zqu__taxcode2__c::VARCHAR                             AS zqu_tax_code_2,
      zqu__taxmode__c::VARCHAR                              AS zqu_tax_mode,
      
      -- charge delivery and deployment
      chargedelivery__c::VARCHAR                            AS charge_delivery,
      chargetier__c::VARCHAR                                AS charge_tier,
      chargedeployment__c::VARCHAR                          AS charge_deployment,
      
      -- project and other flags
      mavenlink_project_flag__c::BOOLEAN                    AS mavenlink_project_flag,
      zqu__deleted__c::BOOLEAN                              AS zqu_deleted,
      zqu__syncstatus__c::VARCHAR                           AS zqu_sync_status,

      -- metadata
      createdbyid::VARCHAR                                  AS created_by_id,
      createddate::TIMESTAMP_TZ                             AS created_date,
      isdeleted::BOOLEAN                                    AS is_deleted,
      lastmodifiedbyid::VARCHAR                             AS last_modified_by_id,
      lastmodifieddate::TIMESTAMP_TZ                        AS last_modified_date,
      _sdc_received_at::TIMESTAMP_TZ                        AS sdc_received_at,
      _sdc_extracted_at::TIMESTAMP_TZ                       AS sdc_extracted_at,
      _sdc_table_version::NUMBER                            AS sdc_table_version,
      _sdc_batched_at::TIMESTAMP_TZ                         AS sdc_batched_at,
      _sdc_sequence::NUMBER                                 AS sdc_sequence,
      systemmodstamp::TIMESTAMP_TZ                          AS system_mod_stamp

    FROM source
)

SELECT *
FROM renamed