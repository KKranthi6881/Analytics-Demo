{% macro update_account_names(account_snapshot_model='prep_crm_account_daily_snapshot', days_to_check=3) %}
  
{% if is_incremental() %}
  -- Identify account name changes using our LAG approach
  WITH account_changes AS (
    SELECT 
      dim_crm_account_id,
      crm_account_name AS current_name,
      LAG(crm_account_name) OVER (
        PARTITION BY dim_crm_account_id 
        ORDER BY snapshot_date
      ) AS previous_name,
      dim_parent_crm_account_id,
      parent_crm_account_name AS current_parent_name,
      LAG(parent_crm_account_name) OVER (
        PARTITION BY dim_crm_account_id 
        ORDER BY snapshot_date
      ) AS previous_parent_name
    FROM {{ ref(account_snapshot_model) }}
    WHERE snapshot_date >= DATEADD(day, -{{ days_to_check }}, CURRENT_DATE())
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY dim_crm_account_id 
      ORDER BY snapshot_date DESC
    ) = 1
    AND (
      crm_account_name != LAG(crm_account_name) OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date)
      OR 
      COALESCE(parent_crm_account_name, '') != COALESCE(LAG(parent_crm_account_name) OVER (
        PARTITION BY dim_crm_account_id ORDER BY snapshot_date
      ), '')
    )
  )
  
  -- Update all historical records for accounts with name changes
  MERGE INTO {{ this }} t
  USING account_changes s
  ON t.dim_crm_account_id = s.dim_crm_account_id
  WHEN MATCHED AND t.crm_account_name != s.current_name THEN
    UPDATE SET t.crm_account_name = s.current_name;
  
  -- Update all historical records for parent account name changes
  MERGE INTO {{ this }} t
  USING account_changes s
  ON t.dim_parent_crm_account_id = s.dim_parent_crm_account_id
  WHEN MATCHED AND t.parent_crm_account_name != s.current_parent_name THEN
    UPDATE SET t.parent_crm_account_name = s.current_parent_name;
{% endif %}

{% endmacro %}