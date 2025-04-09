-- Compare total row counts between two models
-- This query helps validate if the same number of records exists in both tables

-- Example output
-- NEW_COUNT	PRODUCTION_COUNT	ABSOLUTE_DIFFERENCE	PERCENTAGE_DIFFERENCE
-- 488262	488622	360	0.07


-- Replace the variables below with your desired paths of models to compare row counts
SET (model_a, model_b) = (
    'DNEL_PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY'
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