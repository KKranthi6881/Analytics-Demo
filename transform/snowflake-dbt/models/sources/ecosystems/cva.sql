
WITH unioned AS (

  {{ union_tables(
    [
        source('ecosystem', 'cva'),
    ])
  }}

), extracted AS (

  SELECT try_parse_json(jsontext) AS json_text,
         uploaded_at              AS uploaded_at
    FROM unioned

), formatted AS (

  SELECT {{ dbt_utils.generate_surrogate_key(['pi_name', 'org_name', 'pi_definition','is_key','is_public','is_embedded','pi_target', 'pi_metric_target_name', 'pi_monthly_recorded_targets', 'pi_monthly_estimated_targets', 'pi_url']) }} AS unique_key,

    FROM extracted,
    LATERAL FLATTEN(INPUT => json_text)

), deduped AS (

  SELECT *
  FROM formatted
  QUALIFY ROW_NUMBER() OVER (PARTITION BY domain, id ORDER BY uploaded_at DESC) = 1

)

  SELECT *
  FROM deduped