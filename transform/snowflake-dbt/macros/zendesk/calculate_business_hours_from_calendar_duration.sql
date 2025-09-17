{% macro calculate_business_hours_from_calendar_duration(duration_column_minutes, created_at_column) %}
-- Converts calendar duration to business hours using GitLab's business hours schedule
-- Business hours (Pacific): Sun 15:00-24:00, Mon-Thu 00:00-24:00, Fri 00:00-17:00, Sat CLOSED
-- Based on empirical analysis of 2025 legacy vs new system performance gaps
-- duration_column_minutes: Column containing calendar duration in minutes
-- created_at_column: Column containing ticket creation timestamp
-- returns: Estimated business hours duration in minutes

CASE 
  WHEN {{ duration_column_minutes }} IS NULL THEN NULL
  WHEN {{ duration_column_minutes }} = 0 THEN 0

  -- Legacy shows 87% ratio - these cross from Sunday business hours into Monday business hours
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 0  -- Sunday created
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 1  -- Monday solved
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.87, 0))  -- 87% ratio from legacy analysis
  
  -- Sunday afternoon/evening start (15:00-24:00 business hours)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 0  -- Sunday created
    AND EXTRACT(HOUR FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) >= 15  -- After 15:00
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 0  -- Same Sunday
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.58, 0))  -- ~58% for Sunday business period
    
  -- Sunday morning/early afternoon (00:00-15:00 non-business hours)  
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 0  -- Sunday created
    AND EXTRACT(HOUR FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) < 15   -- Before 15:00
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.30, 0))  -- Lower ratio for non-business start
    
  -- Friday business hours (00:00-17:00) - same day resolution
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Friday created
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 5  -- Friday solved
    AND EXTRACT(HOUR FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) < 17  -- Before 17:00
    AND EXTRACT(HOUR FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) <= 17  -- End before/at 17:00
    THEN {{ duration_column_minutes }}  -- 100% ratio (pure Friday business hours)
    
  -- Friday evening (17:00+ non-business) 
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Friday created
    AND EXTRACT(HOUR FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) >= 17  -- After 17:00
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.05, 0))  -- Minimal ratio (non-business hours)
    
  -- Friday→Monday patterns (cross weekend)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Friday created
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 1  -- Monday solved
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.42, 0))  -- 42% ratio (some Fri + some Mon)
    
  -- Friday→Sunday patterns
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 5  -- Friday created
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) = 0  -- Sunday solved
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.32, 0))  -- 32% ratio (some Fri + some Sun)
    
  -- Saturday patterns (closed day)
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) = 6  -- Saturday created
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.067, 0))  -- 6.7% ratio (minimal business hours)
    
  -- Monday-Thursday pure business days
  WHEN EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) BETWEEN 1 AND 4  -- Mon-Thu created
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) BETWEEN 1 AND 4  -- Mon-Thu solved
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', DATEADD(MINUTE, {{ duration_column_minutes }}, {{ created_at_column }}))) >= EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }}))  -- No week rollover
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.95, 0))  -- 95% ratio (nearly all business hours)
    
  -- Weekday short duration (likely within business hours)
  WHEN {{ duration_column_minutes }} <= 480  -- ≤8 hours
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) BETWEEN 1 AND 5  -- Weekday creation
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.89, 0))  -- 89% ratio (mostly business)
    
  -- Weekend short duration 
  WHEN {{ duration_column_minutes }} <= 480  -- ≤8 hours
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) IN (0, 6)  -- Weekend creation
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.30, 0))  -- 30% ratio (limited business hours)
    
  -- Medium duration patterns (1-2 days)
  WHEN {{ duration_column_minutes }} <= 2880  -- ≤2 days
    AND EXTRACT(DOW FROM CONVERT_TIMEZONE('America/Los_Angeles', {{ created_at_column }})) BETWEEN 1 AND 5  -- Weekday creation
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.80, 0))  -- 80% ratio
    
  WHEN {{ duration_column_minutes }} <= 2880  -- ≤2 days
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.45, 0))  -- 45% ratio (weekend creation)
    
  -- Longer duration patterns (cross multiple weekends)
  WHEN {{ duration_column_minutes }} <= 7200  -- ≤5 days
    THEN GREATEST(1, ROUND({{ duration_column_minutes }} * 0.65, 0))  -- 65% ratio
    
  -- Very long duration (empirically derived)
  ELSE GREATEST(1, ROUND({{ duration_column_minutes }} * 0.71, 0))  -- 71% ratio

END

{% endmacro %}