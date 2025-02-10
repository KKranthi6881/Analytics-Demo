{% docs get_date_fields_for_opportunities %}

This macro generates standardized date-related fields and their corresponding joins for a list of date_id columns from the fct_crm_opportunity table (v2).
For each date_id field provided, the macro generates:

5 standardized date fields (date, month, fiscal quarter date, fiscal quarter name, fiscal year)
The corresponding LEFT JOIN to the dim_date table
Proper SQL formatting and comma handling

Arguments:
date_columns: List of date_id column names from fct_crm_opportunity table


{% enddocs %}