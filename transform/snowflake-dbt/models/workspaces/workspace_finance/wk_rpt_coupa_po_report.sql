WITH header AS (
    SELECT *
    FROM {{ ref('coupa_order_header_source')}}
), 
line AS (
    SELECT 
        * 
    FROM {{ ref('coupa_order_line_source')}}
),
account AS (
    SELECT 
        *
    FROM {{ ref('coupa_account_source')}}
),
commodity AS (
    SELECT *
    FROM {{ ref('coupa_commodity_source')}}
),
supplier AS (
    SELECT *
    FROM {{ ref('coupa_supplier_source')}}
),
netsuite_department AS (
    SELECT 
        department_id,
        department_full_name,
        SPLIT_PART(department_full_name,':',1) AS department,
        SPLIT_PART(department_full_name,':',2) AS subdepartment,
    FROM {{ ref('netsuite_departments_source')}}
)

SELECT header.po_id AS po_number,
    supplier.supplier_name AS vendor,
    LISTAGG(line.description,'| ') WITHIN GROUP (ORDER BY line.line_num) AS description,
    LISTAGG(DISTINCT netsuite_department.department,'| ') AS departments,
    LISTAGG(DISTINCT netsuite_department.subdepartment,' | ') AS subdepartments,
    LISTAGG(DISTINCT commodity.commodity_name, '| ') AS commodities,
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
    ON line.account_id = account.account_id
    LEFT JOIN netsuite_department
    ON account.segment_2 = netsuite_department.department_id
GROUP BY 1, 2
HAVING MAX(line.line_end_date) > CURRENT_DATE
ORDER BY po_end_date