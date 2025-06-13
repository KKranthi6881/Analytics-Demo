{{ config(
    materialized='table',
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('sheetload_lead_to_country_code_mapping','sheetload_lead_to_country_code_mapping_source'),
    ('sheetload_lead_country_to_territory_mapping','sheetload_lead_country_to_territory_mapping_source'),
    ('dim_crm_account','dim_crm_account'),
    ('fct_crm_account','fct_crm_account'),
    ('dim_crm_person','dim_crm_person'),
    ('dim_location_country','dim_location_country')
]) }}

, final AS (

  SELECT
    dim_crm_person.dim_crm_person_id,
    COALESCE(
      fct_crm_account.number_of_employees, 
      dim_crm_person.number_of_employees, 
      1
    )                                                                                                  AS number_of_employees_final,
    IFNULL(
      dim_crm_person.company_address_country, 
      dim_crm_person.country
    )                                                                                                  AS person_country_prep,
    IFNULL(
      dim_crm_person.company_address_state, 
      dim_crm_person.state_code
    )                                                                                                  AS person_state_code,
    IFNULL(
      dim_location_country.country_name, 
      person_country_prep
    )                                                                                                  AS report_country_prep,
    sheetload_lead_to_country_code_mapping.standard_country_name                                       AS report_country,
    sheetload_lead_to_country_code_mapping.country_iso_code                                            AS report_country_iso_2_country_code,
    COALESCE(
      dim_crm_account.parent_crm_account_geo, 
      sheetload_lead_country_to_territory_mapping.geo,
      'UNKNOWN'
    )                                                                                                  AS report_geo,
    COALESCE(
      dim_crm_account.parent_crm_account_region, 
      sheetload_lead_country_to_territory_mapping.region,
      'UNKNOWN'
    )                                                                                                  AS report_region,
    COALESCE(
      dim_crm_account.parent_crm_account_area, 
      sheetload_lead_country_to_territory_mapping.area,
      'UNKNOWN'
    )                                                                                                  AS report_area
  FROM dim_crm_person
  LEFT JOIN fct_crm_account
    ON dim_crm_person.dim_crm_account_id = fct_crm_account.dim_crm_account_id
  LEFT JOIN dim_crm_account
    ON dim_crm_person.dim_crm_account_id = dim_crm_account.dim_crm_account_id
  LEFT JOIN dim_location_country
    ON UPPER(person_country_prep) = dim_location_country.iso_2_country_code
  LEFT JOIN sheetload_lead_to_country_code_mapping
    ON UPPER(report_country_prep) = sheetload_lead_to_country_code_mapping.country_name_variant
  LEFT JOIN sheetload_lead_country_to_territory_mapping
    ON report_country_iso_2_country_code = sheetload_lead_country_to_territory_mapping.country_iso_code
      AND number_of_employees_final BETWEEN IFNULL(sheetload_lead_country_to_territory_mapping.min_employees, 0) 
                                        AND sheetload_lead_country_to_territory_mapping.max_employees

)

SELECT *
FROM final