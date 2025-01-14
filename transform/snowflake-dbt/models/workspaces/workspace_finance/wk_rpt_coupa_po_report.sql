WITH header AS (
    SELECT *
    FROM {{ source('coupa_sandbox', 'order_header')}}
), 
line AS (
    SELECT 
        *, 
        NULLIF(custom_fields['amort-start-date'], '')::DATE AS po_start_date,
        NULLIF(custom_fields['amort-end-date'], '')::DATE AS po_end_date  
    FROM {{ source('coupa_sandbox', 'order_line')}}
),
account AS (
    SELECT 
        *,
        SPLIT_PART(account.name,'-',2) AS department
    FROM {{ source('coupa_sandbox', 'account')}}
),
commodity AS (
    SELECT *
    FROM {{ source('coupa_sandbox', 'commodity')}}
),
supplier AS (
    SELECT *
    FROM {{ source('coupa_sandbox', 'supplier')}}
)

SELECT header.po_number AS po_number,
    supplier.name AS vendor,
    account.department,
    commodity.name AS commodity,
    LISTAGG(line.description, '| ') AS description,
    MIN(line.po_start_date) AS po_start_date,
    MAX(line.po_end_date) AS po_end_date,
    SUM(line.price) AS total_contract_value
FROM header
    LEFT JOIN line
    ON header.po_number = line.order_header_number
    LEFT JOIN supplier
    ON header.supplier_id = supplier.id
    LEFT JOIN commodity
    ON line.commodity_id = commodity.id
    LEFT JOIN account
    ON line.account_id = account.id
WHERE po_end_date >= CURRENT_DATE()
GROUP BY 1, 2, 3, 4