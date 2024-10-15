WITH source AS (

  SELECT *
  FROM {{ source('gitlab_data_yaml', 'cloud_connector') }}

),

renamed AS (

  SELECT DISTINCT
    DATE_TRUNC('day', source.uploaded_at)::DATE                                                                                                              AS snapshot_date,
    f.key                                                                                                                                                    AS environment_name,
    f1.value['backend']::VARCHAR                                                                                                                             AS backend,
    f1.key                                                                                                                                                   AS feature_name,
    f2.key                                                                                                                                                   AS bundled_with_add_on_name,
    f3.value::VARCHAR                                                                                                                                        AS unit_primitive_name,
    f1.value['cut_off_date']::VARCHAR                                                                                                                        AS cut_off_date,
    f1.value['min_gitlab_version']::VARCHAR                                                                                                                  AS min_gitlab_version,
    f1.value['min_gitlab_version_for_free_access']::VARCHAR                                                                                                  AS min_gitlab_version_for_free_access,
    ROW_NUMBER() OVER (PARTITION BY DATE_TRUNC('day', source.uploaded_at)::DATE, environment_name, backend, feature_name, bundled_with_add_on_name, unit_primitive_name ORDER BY source.uploaded_at DESC)
      AS row_num
  FROM source,
    LATERAL FLATTEN(input => jsontext) AS f,
    LATERAL FLATTEN(input => f.value['services']) AS f1,
    LATERAL FLATTEN(input => f1.value['bundled_with']) AS f2,
    LATERAL FLATTEN(input => f2.value['unit_primitives']) AS f3
  QUALIFY row_num = 1
  ORDER BY environment_name, feature_name, bundled_with_add_on_name, unit_primitive_name

)

SELECT
  renamed.*,
  {{ dbt_utils.generate_surrogate_key(
      [
         'environment_name',
         'backend',
         'feature_name',
         'bundled_with_add_on_name',
         'unit_primitive_name',
      ]
     ) }} AS cloud_connector_configuration_snapshot_id
FROM renamed
