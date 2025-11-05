{{
    config(
        tags=["product", "mnpi_exception"],
        materialized = "table"
    )
}}

{{ simple_cte([
    ('rpt_plg_funnel', 'rpt_plg_funnel'),
    ('dim_date', 'dim_date')
  ]) 
}},

basic_metrics AS ( --metrics anchored on trial start or creation date

  SELECT
    date_day, --date_day = COALESCE(first_trial_start_date, created_date)
    deployment_type,
    IFNULL(product_entity_contains_valuable_signup::VARCHAR, 'Unknown') AS product_entity_contains_valuable_signup,
    has_team_activation,
    COUNT(DISTINCT IFF(source_type = 'Trial', product_entity_id, NULL)) AS trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Trial' AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS valuable_trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE'), product_entity_id, NULL)) AS free_signups, --only EE for S-M free signups
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE') AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS valuable_free_signups --only EE for S-M free signups
  FROM rpt_plg_funnel
  WHERE namespace_type_or_ping_edition IN ('Group', 'EE', 'CE') --only Group namespaces for .com, both CE and EE for S-M trials
    AND date_day < CURRENT_DATE --only complete cohorts
  GROUP BY 1,2,3,4

), activation_maturity_metrics AS ( --metrics anchored on team activation maturity date (created + 14 days)

  SELECT
    DATEADD('day', 14, created_date) AS activation_maturity_date,
    deployment_type,
    IFNULL(product_entity_contains_valuable_signup::VARCHAR, 'Unknown') AS product_entity_contains_valuable_signup,
    has_team_activation,
    COUNT(DISTINCT IFF(source_type = 'Trial', product_entity_id, NULL)) AS activation_maturity_trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Trial' AND has_team_activation = TRUE, product_entity_id, NULL)) AS activation_maturity_trial_activations,
    COUNT(DISTINCT IFF(source_type = 'Trial' AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS activation_maturity_valuable_trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Trial' AND product_entity_contains_valuable_signup = TRUE AND has_team_activation = TRUE, product_entity_id, NULL)) AS activation_maturity_valuable_trial_activations,
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE'), product_entity_id, NULL)) AS activation_maturity_free_signups, --only EE for S-M free signups
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE') AND has_team_activation = TRUE, product_entity_id, NULL)) AS activation_maturity_free_activations, --only EE for S-M free signups
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE') AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS activation_maturity_valuable_free_signups, --only EE for S-M free signups
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE') AND product_entity_contains_valuable_signup = TRUE AND has_team_activation = TRUE, product_entity_id, NULL)) AS activation_maturity_valuable_free_activations --only EE for S-M free signups
  FROM rpt_plg_funnel
  WHERE namespace_type_or_ping_edition IN ('Group', 'EE', 'CE') --only Group namespaces for .com, both CE and EE for S-M trials
    AND activation_maturity_date < CURRENT_DATE --only complete cohorts
  GROUP BY 1,2,3,4

), conversion_maturity_metrics AS ( --metrics anchored on conversion maturity date (trial start/creation + 45 days)

  SELECT
    DATEADD('day', 45, date_day) AS conversion_maturity_date, --date_day = COALESCE(first_trial_start_date, created_date)
    deployment_type,
    IFNULL(product_entity_contains_valuable_signup::VARCHAR, 'Unknown') AS product_entity_contains_valuable_signup,
    has_team_activation,
    COUNT(DISTINCT IFF(source_type = 'Trial', product_entity_id, NULL)) AS conversion_maturity_trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Trial' AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS conversion_maturity_valuable_trial_starts,
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE'), product_entity_id, NULL)) AS conversion_maturity_free_signups, --only EE for S-M free signups
    COUNT(DISTINCT IFF(source_type = 'Free' AND namespace_type_or_ping_edition IN ('Group', 'EE') AND product_entity_contains_valuable_signup = TRUE, product_entity_id, NULL)) AS conversion_maturity_valuable_free_signups --only EE for S-M free signups
  FROM rpt_plg_funnel
  WHERE namespace_type_or_ping_edition IN ('Group', 'EE', 'CE') --only Group namespaces for .com, both CE and EE for S-M trials
    AND conversion_maturity_date < CURRENT_DATE --only complete cohorts
  GROUP BY 1,2,3,4

), unioned AS (

  /*
  A UNION is required because Self-Managed data is not available daily (but rather weekly) in 
  rpt_plg_funnel, and the different metrics are anchored on different dates. As such, records 
  from basic_metrics and activation_maturity_metrics come in on one day of the week (Mondays), 
  and records from conversion_maturity_metrics come in on a different day of the week (Thursdays). 
  Due to the JOINs on more than just date (i.e., deployment_type, 
  product_entity_contains_valuable_signup, and has_team_activation), the records from 
  conversion_maturity_metrics would not appear without the UNION (since they are anchored to a 
  different date than basic_metrics). Therefore, we need the UNION to have complete coverage of 
  all Self-Managed metrics. (See more details in dbt docs)
  */

  SELECT
    dim_date.date_actual AS reporting_date,
    COALESCE(basic_metrics.deployment_type, activation_maturity_metrics.deployment_type, conversion_maturity_metrics.deployment_type) AS deployment_type,
    COALESCE(basic_metrics.product_entity_contains_valuable_signup, activation_maturity_metrics.product_entity_contains_valuable_signup, conversion_maturity_metrics.product_entity_contains_valuable_signup) AS product_entity_contains_valuable_signup,
    COALESCE(basic_metrics.has_team_activation, activation_maturity_metrics.has_team_activation, conversion_maturity_metrics.has_team_activation) AS has_team_activation,
    basic_metrics.* EXCLUDE(date_day, deployment_type, product_entity_contains_valuable_signup, has_team_activation),
    activation_maturity_metrics.* EXCLUDE(activation_maturity_date, deployment_type, product_entity_contains_valuable_signup, has_team_activation),
    conversion_maturity_metrics.* EXCLUDE(conversion_maturity_date, deployment_type, product_entity_contains_valuable_signup, has_team_activation)
  FROM dim_date
  LEFT JOIN basic_metrics
    ON dim_date.date_actual = basic_metrics.date_day
  LEFT JOIN activation_maturity_metrics
    ON dim_date.date_actual = activation_maturity_metrics.activation_maturity_date
    AND basic_metrics.deployment_type = activation_maturity_metrics.deployment_type
    AND basic_metrics.product_entity_contains_valuable_signup = activation_maturity_metrics.product_entity_contains_valuable_signup
    AND basic_metrics.has_team_activation = activation_maturity_metrics.has_team_activation
  LEFT JOIN conversion_maturity_metrics
    ON dim_date.date_actual = conversion_maturity_metrics.conversion_maturity_date
    AND basic_metrics.deployment_type = conversion_maturity_metrics.deployment_type
    AND basic_metrics.product_entity_contains_valuable_signup = conversion_maturity_metrics.product_entity_contains_valuable_signup
    AND basic_metrics.has_team_activation = conversion_maturity_metrics.has_team_activation
  WHERE dim_date.date_actual < CURRENT_DATE --no future dates
    AND dim_date.date_actual >= DATEADD('month', -24, DATE_TRUNC('month', CURRENT_DATE)) --last 24 months (which is how far back complete activation data goes)

  UNION

  SELECT
    dim_date.date_actual AS reporting_date,
    COALESCE(conversion_maturity_metrics.deployment_type, basic_metrics.deployment_type, activation_maturity_metrics.deployment_type) AS deployment_type,
    COALESCE(conversion_maturity_metrics.product_entity_contains_valuable_signup, basic_metrics.product_entity_contains_valuable_signup, activation_maturity_metrics.product_entity_contains_valuable_signup) AS product_entity_contains_valuable_signup,
    COALESCE(conversion_maturity_metrics.has_team_activation, basic_metrics.has_team_activation, activation_maturity_metrics.has_team_activation) AS has_team_activation,
    basic_metrics.* EXCLUDE(date_day, deployment_type, product_entity_contains_valuable_signup, has_team_activation),
    activation_maturity_metrics.* EXCLUDE(activation_maturity_date, deployment_type, product_entity_contains_valuable_signup, has_team_activation),
    conversion_maturity_metrics.* EXCLUDE(conversion_maturity_date, deployment_type, product_entity_contains_valuable_signup, has_team_activation)
  FROM dim_date
  LEFT JOIN conversion_maturity_metrics
    ON dim_date.date_actual = conversion_maturity_metrics.conversion_maturity_date
  LEFT JOIN basic_metrics
    ON dim_date.date_actual = basic_metrics.date_day
    AND conversion_maturity_metrics.deployment_type = basic_metrics.deployment_type
    AND conversion_maturity_metrics.product_entity_contains_valuable_signup = basic_metrics.product_entity_contains_valuable_signup
    AND conversion_maturity_metrics.has_team_activation = basic_metrics.has_team_activation
  LEFT JOIN activation_maturity_metrics
    ON dim_date.date_actual = activation_maturity_metrics.activation_maturity_date
    AND conversion_maturity_metrics.deployment_type = activation_maturity_metrics.deployment_type
    AND conversion_maturity_metrics.product_entity_contains_valuable_signup = activation_maturity_metrics.product_entity_contains_valuable_signup
    AND conversion_maturity_metrics.has_team_activation = activation_maturity_metrics.has_team_activation
  WHERE dim_date.date_actual < CURRENT_DATE --no future dates
    AND dim_date.date_actual >= DATEADD('month', -24, DATE_TRUNC('month', CURRENT_DATE)) --last 24 months (which is how far back complete activation data goes)

)

SELECT
  *,
  {{ dbt_utils.generate_surrogate_key(['reporting_date', 'deployment_type', 'product_entity_contains_valuable_signup', 'has_team_activation']) }} AS primary_key
FROM unioned
