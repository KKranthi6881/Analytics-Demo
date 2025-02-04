WITH header AS (
    SELECT *
    FROM {{ ref('order_header')}}
), 
line AS (
    SELECT 
        * 
    FROM {{ ref('order_line')}}
),
account AS (
    SELECT 
        *,
        SPLIT_PART(account.name,'-',2) AS department
    FROM {{ source('coupa', 'account')}}
),
commodity AS (
    SELECT *
    FROM {{ source('coupa', 'commodity')}}
),
supplier AS (
    SELECT *
    FROM {{ ref('supplier')}}
)

SELECT header.po_number AS po_number,
    supplier.supplier_name AS vendor,
    account.department,
    commodity.commodity_name AS commodity,
    LISTAGG(line.line_description, '| ') AS description,
    MIN(line.line_start_date) AS po_start_date,
    MAX(line.line_end_date) AS po_end_date,
    SUM(line.line_usd_price) AS total_contract_value
FROM header
    LEFT JOIN line
    ON header.po_number = line.order_header_number
    LEFT JOIN supplier
    ON header.supplier_id = supplier.supplier_id
    LEFT JOIN commodity
    ON line.commodity_id = commodity.commodity_id
    LEFT JOIN account
    ON line.account_id = account.id
WHERE po_end_date >= CURRENT_DATE()
GROUP BY 1, 2, 3, 4