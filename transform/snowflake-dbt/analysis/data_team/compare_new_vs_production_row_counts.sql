-- Compare total row counts between two models
-- This query helps validate if the same number of records exist in both tables

-- Replace the variables below with your desired paths of models to compare row counts
SET (model_a, model_b) = (
    '"23192-FCT-CRM-OPPORTUNITY-V2-MIGRATION-MART-CRM-OPPORTUNITY-STAMPED-HIERARCHY-HIST_PROD".RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY_STAMPED_HIERARCHY_HIST'
);

-- Calculate row counts for each model
WITH model_a_count AS (
    SELECT COUNT(*) AS row_count
    FROM identifier($model_a)
),
model_b_count AS (
    SELECT COUNT(*) AS row_count
    FROM identifier($model_b)
)

-- Compare the counts with difference metrics
SELECT 
    NVL(a.row_count, 0) AS new_count,
    NVL(b.row_count, 0) AS production_count,
    NVL(b.row_count, 0) - NVL(a.row_count, 0) AS absolute_difference,
    CASE 
        WHEN NVL(a.row_count, 0) = 0 THEN NULL
        ELSE ROUND((NVL(b.row_count, 0) - NVL(a.row_count, 0)) / NULLIF(a.row_count, 0) * 100, 2)
    END AS percentage_difference
FROM model_a_count a
CROSS JOIN model_b_count b;