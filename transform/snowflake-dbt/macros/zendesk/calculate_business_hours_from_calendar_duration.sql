{% macro calculate_business_hours_from_calendar_duration(duration_column_minutes, created_at_column) %}
-- Converts calendar duration to business hours using pattern-based ratios
-- duration_column_minutes: Column containing calendar duration in minutes
-- created_at_column: Column containing ticket creation timestamp
-- returns: Estimated business hours duration in minutes

CASE 
  WHEN {{ duration_column_minutes }} IS NULL THEN NULL
  WHEN {{ duration_column_minutes }} = 0 THEN 0
  
  -- weekday-only tickets (1.0 ratio)
  -- Detect tickets that start and end on weekdays without crossing weekends
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) BETWEEN 1 AND 5  -- Created Mon-Fri
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) BETWEEN 1 AND 5  -- Solved Mon-Fri
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) >= EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }}))  -- No week rollover
    AND {{ duration_column_minutes }} <= 7200  -- ≤5 days max
    THEN {{ duration_column_minutes }}  -- Keep 1.0 ratio for weekday-only tickets
  
  -- Saturday→Sunday: Extremely low business hours (PROD legacy shows 6.7% avg ratio)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 6  -- Created Saturday
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 0  -- Solved Sunday
    AND {{ duration_column_minutes }} <= 5760  -- ≤4 days max
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.067, 0))  -- 6.7% ratio (match PROD legacy)
    
  -- Sunday→Sunday: Low business hours (PROD legacy shows 29% avg ratio)  
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 0  -- Created Sunday
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 0  -- Solved Sunday
    AND {{ duration_column_minutes }} <= 2880  -- ≤2 days max
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.29, 0))   -- 29% ratio 
    
  -- Friday→Sunday: Medium business hours (PROD legacy shows 32% avg ratio)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Created Friday
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 0  -- Solved Sunday
    AND {{ duration_column_minutes }} <= 7200  -- ≤5 days max
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.32, 0))  -- 32% ratio 
  
  -- Friday-to-Monday pattern (refined to match PROD legacy)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Created Friday
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 1  -- Solved Monday
    AND {{ duration_column_minutes }} <= 10080  -- ≤7 days max
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.42, 0))  -- 42% ratio (match PROD legacy avg)
  
  -- Other weekend creation patterns
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) IN (0, 6)  -- Weekend creation
    AND {{ duration_column_minutes }} <= 480  -- ≤8 hours
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.15, 0))  -- 15% ratio for other short weekend patterns
  
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) IN (0, 6)  -- Weekend creation
    AND {{ duration_column_minutes }} <= 1440  -- ≤1 day  
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.25, 0))  -- 25% ratio for other medium weekend patterns
  
  -- Standard duration-based multipliers for remaining cases
  -- These handle complex patterns that don't fit specific weekend categories
  WHEN {{ duration_column_minutes }} <= 480 THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.75, 0))     -- ≤8hrs: 75% (mostly weekday)
  WHEN {{ duration_column_minutes }} <= 1440 THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.85, 0))    -- ≤1day: 85% (mostly weekday)  
  WHEN {{ duration_column_minutes }} <= 2880 THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.70, 0))    -- ≤2days: 70% (some weekend)
  WHEN {{ duration_column_minutes }} <= 7200 THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.65, 0))    -- ≤5days: 65% (cross weekend)
  ELSE GREATEST(1, ROUND({{ duration_column_minutes }} * 0.71, 0))                                        -- >5days: 71% (long duration)
END
{% endmacro %}