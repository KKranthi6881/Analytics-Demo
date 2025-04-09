-- Query to only compare SUM of a measure in production and new schema

-- Example output
-- NEW_SUM	PRODUCTION_SUM	DIFFERENCE	PERCENTAGE_DIFFERENCE
-- xxxxx	xxxxxx	xxxx	0.29

-- Replace the variables below with your desired paths and field to sum
SET (model_a, model_b, measure_column) = (
    'DNEL_PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY',
    'net_arr'
);

-- Direct comparison of total sums with difference calculations
SELECT 
    (SELECT SUM(identifier($measure_column)) FROM identifier($model_a)) AS new_sum,
    (SELECT SUM(identifier($measure_column)) FROM identifier($model_b)) AS production_sum,
    NVL(production_sum, 0) - NVL(new_sum, 0) AS difference,
    CASE 
        WHEN NVL(new_sum, 0) = 0 THEN NULL
        ELSE ROUND((NVL(production_sum, 0) - NVL(new_sum, 0)) / NULLIF(new_sum, 0) * 100, 2)
    END AS percentage_difference;