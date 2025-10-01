{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('fct_crm_person', 'fct_crm_person'),
    ('dim_crm_person', 'dim_crm_person'),
    ('fct_crm_opportunity', 'fct_crm_opportunity'),
    ('dim_crm_opportunity', 'dim_crm_opportunity'),
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags')
]) }}

WITH person_data AS (
  SELECT 
    fct_crm_person.dim_crm_person_id,
    fct_crm_person.dim_crm_account_id,
    fct_crm_person.inquiry_date                                                                                         AS inquiry_date_pt,
    fct_crm_person.mql_datetime_first_pt                                                                                AS mql_date_first_pt,
    fct_crm_person.mql_datetime_latest_pt                                                                               AS mql_date_latest_pt,
    GREATEST(fct_crm_person.inquiry_date, fct_crm_person.mql_datetime_first_pt)                                         AS order_type_first_date,
    GREATEST(fct_crm_person.inquiry_date, fct_crm_person.mql_datetime_first_pt, fct_crm_person.mql_datetime_latest_pt)  AS order_type_last_date,
    dim_crm_person.is_first_order_person
  FROM 
    fct_crm_person
  INNER JOIN 
    dim_crm_person
    ON fct_crm_person.dim_crm_person_id = dim_crm_person.dim_crm_person_id
),

opportunity_data AS (
  SELECT 
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_crm_opportunity_flags.is_net_arr_pipeline_created,
    fct_crm_opportunity.arr_created_date,
    fct_crm_opportunity.close_date,
    fct_crm_opportunity.net_arr,
    dim_crm_opportunity.order_type
  FROM 
    fct_crm_opportunity
  INNER JOIN 
    dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN 
    dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE 
    dim_crm_opportunity.order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth') 
    AND dim_crm_opportunity_flags.is_net_arr_pipeline_created = TRUE
),

derived_order_type_first AS (
  SELECT 
    person_data.dim_crm_person_id,
    person_data.dim_crm_account_id,
    person_data.order_type_first_date,
    person_data.order_type_last_date,
    opportunity_data.arr_created_date,
    opportunity_data.order_type
  FROM 
    person_data
  LEFT JOIN 
    opportunity_data 
    ON opportunity_data.dim_crm_account_id = person_data.dim_crm_account_id
    AND opportunity_data.arr_created_date >= person_data.order_type_first_date
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY person_data.dim_crm_person_id 
    ORDER BY 
      opportunity_data.arr_created_date ASC,
      opportunity_data.order_type ASC,  -- Prioritizes '1. New - First Order'
      opportunity_data.dim_crm_opportunity_id ASC
  ) = 1 
),

derived_order_type_last AS (
  SELECT 
    person_data.dim_crm_person_id,
    person_data.dim_crm_account_id,
    person_data.order_type_first_date,
    person_data.order_type_last_date,
    opportunity_data.arr_created_date,
    opportunity_data.order_type
  FROM 
    person_data
  LEFT JOIN 
    opportunity_data 
    ON opportunity_data.dim_crm_account_id = person_data.dim_crm_account_id 
    AND opportunity_data.arr_created_date >= person_data.order_type_last_date
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY person_data.dim_crm_person_id 
    ORDER BY 
      opportunity_data.arr_created_date ASC,
      opportunity_data.order_type ASC,  -- Prioritizes '1. New - First Order'
      opportunity_data.dim_crm_opportunity_id ASC
  ) = 1 
),

final_mapping AS (
  SELECT 
    person_data.dim_crm_person_id,
    CASE 
      WHEN derived_order_type_first.order_type = '1. New - First Order' 
        THEN 'First Order'
      WHEN derived_order_type_first.order_type = '2. New - Connected' 
        THEN 'Growth'
      WHEN derived_order_type_first.order_type = '3. Growth' 
        THEN 'Growth'
      WHEN person_data.is_first_order_person = TRUE 
        THEN 'First Order'
      WHEN person_data.is_first_order_person = FALSE 
        THEN 'Growth'
    END AS person_order_type_first,
    CASE 
      WHEN derived_order_type_last.order_type = '1. New - First Order' 
        THEN 'First Order'
      WHEN derived_order_type_last.order_type = '2. New - Connected' 
        THEN 'Growth'
      WHEN derived_order_type_last.order_type = '3. Growth' 
        THEN 'Growth'
      WHEN person_data.is_first_order_person = TRUE 
        THEN 'First Order'
      WHEN person_data.is_first_order_person = FALSE 
        THEN 'Growth'
    END AS person_order_type_last
  FROM 
    person_data
  LEFT JOIN 
    derived_order_type_first
    ON person_data.dim_crm_person_id = derived_order_type_first.dim_crm_person_id 
  LEFT JOIN 
    derived_order_type_last
    ON person_data.dim_crm_person_id = derived_order_type_last.dim_crm_person_id 
)

SELECT 
  * 
FROM 
  final_mapping
