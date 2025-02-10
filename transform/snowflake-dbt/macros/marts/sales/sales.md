{% docs get_date_fields_for_opportunities %}

This macro generates standardized date-related fields and their corresponding joins for a list of date_id columns from the fct_crm_opportunity table (v2).
For each date_id field provided, the macro generates:

5 standardized date fields (date, month, fiscal quarter date, fiscal quarter name, fiscal year)
The corresponding LEFT JOIN to the dim_date table
Proper SQL formatting and comma handling

Arguments:
date_columns: List of date_id column names from fct_crm_opportunity table
Returns a SQL snippet containing:

crm_opportunity_snapshot_id as the first field
Standardized date fields for each input date_id
FROM clause referencing fct_crm_opportunity v2
All necessary LEFT JOINs to dim_date

Example Usage:
WITH fct_dates_combined AS (
SELECT
{{ get_date_fields_for_opportunities([
'created_date_id',
'close_date_id'
]) }}
)
Output Fields (for each date_id, e.g., 'created_date_id'):

{prefix}_date: Actual date
{prefix}_month: First day of the month
{prefix}_fiscal_quarter_date: First day of fiscal quarter
{prefix}_fiscal_quarter_name: Fiscal quarter name
{prefix}_fiscal_year: Fiscal year

Dependencies:

dim_date reference table
fct_crm_opportunity v2

Notes:

The macro automatically includes crm_opportunity_snapshot_id at the start
All joins are LEFT JOINs to preserve all records from fct_crm_opportunity
Field naming follows the pattern: remove '_date_id' suffix for join alias, remove '_date' for field prefix

{% enddocs %}