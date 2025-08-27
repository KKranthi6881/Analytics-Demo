WITH dedup_id AS (

  SELECT
    *,
    ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) AS rank_id
  FROM {{ source('customers', 'customers_db_customers') }}
  QUALIFY rank_id = 1

),

dedup_email AS (

  SELECT
    *,
    -- Customers may request we delete their data and later create a new customer record with the same email.  
    -- While the database enforces email uniqueness, the WH retains deleted records until  
    -- the monthly full refresh, which can temporarily cause duplicates
    ROW_NUMBER() OVER (PARTITION BY email ORDER BY created_at DESC) AS rank_email
  FROM dedup_id
  QUALIFY rank_email = 1

),

renamed AS (

  SELECT DISTINCT
    id::NUMBER                      AS customer_id,
    first_name::VARCHAR             AS customer_first_name,
    last_name::VARCHAR              AS customer_last_name,
    email::VARCHAR                  AS customer_email,
    created_at::TIMESTAMP           AS customer_created_at,
    updated_at::TIMESTAMP           AS customer_updated_at,
    sign_in_count::NUMBER           AS sign_in_count,
    current_sign_in_at::TIMESTAMP   AS current_sign_in_at,
    last_sign_in_at::TIMESTAMP      AS last_sign_in_at,
    phone_number::VARCHAR           AS customer_phone_number,
    provider::VARCHAR               AS customer_provider,
    NULLIF(uid, '')::VARCHAR        AS customer_provider_user_id,
    country::VARCHAR                AS country,
    state::VARCHAR                  AS state,
    city::VARCHAR                   AS city,
    vat_code::VARCHAR               AS vat_code,
    company::VARCHAR                AS company,
    company_size::VARCHAR           AS company_size,
    salesforce_account_id::VARCHAR  AS sfdc_account_id,
    billable::BOOLEAN               AS customer_is_billable,
    confirmed_at::TIMESTAMP         AS confirmed_at,
    confirmation_sent_at::TIMESTAMP AS confirmation_sent_at
  FROM dedup_email

)

SELECT *
FROM renamed
