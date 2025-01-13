

SELECT header.po_number AS po_number,
    supplier.name AS vendor,
    MIN(line.description) AS description,
    SPLIT_PART(account.name,'-',2) AS department,
    commodity.name AS commodity,
    MIN(NULLIF(line.custom_fields['amort-start-date'], '')::DATE) AS po_start_date,
    MAX(NULLIF(line.custom_fields['amort-end-date'], '')::DATE) AS po_end_date,
    SUM(line.price) AS total_contract_value
FROM raw.coupa_sandbox.order_header AS header
    LEFT JOIN raw.coupa_sandbox.order_line AS line
    ON header.po_number = line.order_header_number
    LEFT JOIN raw.coupa_sandbox.supplier AS supplier
    ON header.supplier_id = supplier.id
    LEFT JOIN raw.coupa_sandbox.commodity AS commodity
    ON line.commodity_id = commodity.id
    LEFT JOIN RAW.COUPA_SANDBOX.ACCOUNT
    ON line.account_id = account.id
WHERE NULLIF(line.custom_fields['amort-end-date'], '')::DATE >= CURRENT_DATE()
GROUP BY header.po_number, supplier.name, commodity.name, account.name;