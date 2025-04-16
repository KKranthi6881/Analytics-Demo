-- Query to compare the SUM of a measure column grouped by a dimension between two models
-- This helps identify discrepancies of aggregations within specific categories or segments

-- Example output
-- GROUPED_BY	DIFFERENCE	PERCENTAGE_DIFFERENCE
-- SEGMENT_A	xxxxx	     0.2 
-- SEGMENT_B	xxxxx	     0.1 


-- Replace the variables below with your desired paths and field to sum as well as what to group by 
SET (model_a, model_b, measure_column, group_by_column) = (
    'DNEL_PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY',
    'PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_OPPORTUNITY',
    'net_arr',
    'report_segment'
);

-- Calculate grouped sums for first model
WITH model_a_counts AS (
    SELECT 
        COALESCE(TRIM(identifier($group_by_column)), 'UNKNOWN') AS group_value,
        SUM(identifier($measure_column)) AS measure_sum
    FROM identifier($model_a)
    GROUP BY 1
),
-- Calculate grouped sums for second model
model_b_counts AS (
    SELECT 
        COALESCE(TRIM(identifier($group_by_column)), 'UNKNOWN') AS group_value,
        SUM(identifier($measure_column)) AS measure_sum
    FROM identifier($model_b)
    GROUP BY 1
),
-- Compare the sums with differences for each group, hiding actual amounts
final AS (
    SELECT 
        COALESCE(a.group_value, b.group_value) AS grouped_by,
        NVL(a.measure_sum, 0) AS new_sum,
        NVL(b.measure_sum, 0) AS prod_sum,
        NVL(b.measure_sum, 0) - NVL(a.measure_sum, 0) AS difference,
        CASE 
            WHEN NVL(a.measure_sum, 0) = 0 THEN NULL
            ELSE ROUND((NVL(b.measure_sum, 0) - NVL(a.measure_sum, 0)) / NULLIF(a.measure_sum, 0) * 100, 4)
        END AS percentage_difference
    FROM model_a_counts a
    FULL OUTER JOIN model_b_counts b ON 
        COALESCE(TRIM(a.group_value), 'UNKNOWN') = COALESCE(TRIM(b.group_value), 'UNKNOWN')
)

-- Select only non-sensitive fields from final results
SELECT 
    grouped_by,
    new_sum, -- only share actual amounts via a Google Sheet linked to a MR rather than sharing the results directly in the MR (for SAFE reasons)
    prod_sum, -- only share actual amounts via a Google Sheet linked to a MR rather than sharing the results directly in the MR (for SAFE reasons)
    difference,
    percentage_difference
FROM final
ORDER BY ABS(percentage_difference) DESC NULLS LAST, ABS(difference) DESC;