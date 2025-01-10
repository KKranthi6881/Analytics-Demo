--Sum PO Line amounts by PO Number

SELECT order_header_number AS po_number,
--order_header.supplier_id need to pull this by joining 
   MIN(CUSTOM_FIELDS['amort-start-date']::DATE) AS PO_Start_Date,
   MAX(CUSTOM_FIELDS['amort-end-date']::DATE) AS PO_End_Date,
   SUM(price) AS total_contract_value
FROM {{ source('coupa_sandbox', 'order_line')}}
GROUP BY order_header_number