WITH project_ancestry AS (

    SELECT
      source_primary_key,
      LISTAGG(folder_name, '/') WITHIN GROUP (ORDER BY hierarchy_level DESC) AS full_path
    FROM {{ ref('prep_gcp_billing_project_ancestry') }}
    WHERE hierarchy_level > 1
    GROUP BY 1

), export AS (

    SELECT 
      gcp_billing_line_item.*,
      project_ancestry.full_path
    FROM {{ ref('fct_gcp_billing_line_item') }}
    INNER JOIN project_ancestry
      ON source.primary_key = project_ancestry.source_primary_key

), infra_labels AS (

    SELECT * 
    FROM {{ ref('prep_gcp_billing_resource_label') }}
    WHERE resource_label_key = 'gl_product_category'

), env_labels AS (

    SELECT * 
    FROM {{ ref('prep_gcp_billing_resource_label') }}
    WHERE resource_label_key = 'env'

), runner_labels AS (

    SELECT
      source_primary_key,
      CASE
        WHEN resource_label_value LIKE '%gpu%' 
          THEN
            CASE 
              WHEN resource_label_value LIKE '%runners-manager-saas-linux-medium-%' 
                THEN '8 - shared saas runners gpu - medium'
              WHEN resource_label_value LIKE '%runners-manager-saas-linux-large-%' 
                THEN '9 - shared saas runners gpu - large'
              ELSE resource_label_value
            END
        WHEN resource_label_value LIKE '%runners-manager-shared-blue-%' 
          THEN '2 - shared saas runners - small'
        WHEN resource_label_value LIKE '%runners-manager-shared-green-%' 
          THEN '2 - shared saas runners - small'
        WHEN resource_label_value LIKE '%gitlab-shared-runners-manager-%' 
          THEN '1 - shared gitlab org runners'
        WHEN resource_label_value LIKE '%shared-runners-manager-%' 
          THEN '2 - shared saas runners - small'
        WHEN resource_label_value LIKE '%runners-manager-saas-linux-small-amd64-%' 
          THEN '2 - shared saas runners - small'
        WHEN resource_label_value LIKE '%runners-manager-saas-linux-medium-amd64-%' 
          THEN '3 - shared saas runners - medium'
        WHEN resource_label_value LIKE '%runners-manager-saas-linux-large-amd64-%' 
          THEN '4 - shared saas runners - large'
        WHEN resource_label_value LIKE '%runners-manager-saas-linux-xlarge-amd64-%' 
          THEN '10 - shared saas runners - xlarge'
        WHEN resource_label_value LIKE '%runners-manager-saas-linux-2xlarge-amd64-%' 
          THEN '11 - shared saas runners - 2xlarge'
        WHEN resource_label_value LIKE '%runners-manager-saas-macos-staging-%' 
          THEN 'runners-manager-saas-macos-staging-'
        WHEN resource_label_value LIKE '%runners-manager-saas-macos%-m1-%' 
          THEN '5 - shared saas macos runners'
        WHEN resource_label_value LIKE '%runners-manager-shared-gitlab-org-%' 
          THEN '1 - shared gitlab org runners' --'1 - shared gitlab org runners'
        WHEN resource_label_value LIKE '%runners-manager-private-%' 
          THEN '6 - private internal runners'
        WHEN resource_label_value LIKE '%private-runners-manager-%' 
          THEN '6 - private internal runners'
        WHEN (resource_label_value LIKE '%instances/runner-%' AND resource_label_value LIKE '%shared-gitlab-org-%') 
          THEN '1 - shared gitlab org runners'
        WHEN (resource_label_value LIKE '%instances/runner-%' AND resource_label_value LIKE '%amd64%') 
          THEN 'runners-saas'
        WHEN (resource_label_value LIKE '%instances/runner-%' AND resource_label_value LIKE '%s-shared-%') 
          THEN '2 - shared saas runners - small'
        WHEN (resource_label_value LIKE '%instances/runner-%' AND resource_label_value LIKE '%-shared-%' AND resource_label_value NOT LIKE '%gitlab%') 
          THEN '2 - shared saas runners - small'
        WHEN (resource_label_value LIKE '%instances/runner-%' AND resource_label_value LIKE '%-private-%') 
          THEN '6 - private internal runners'
        WHEN resource_label_value LIKE '%gke-runners-gke-default-pool-%' 
          THEN 'gke-runners-gke-default-pool-'
        WHEN resource_label_value LIKE '%test-machine-%' 
          THEN 'test-machine-'
        WHEN resource_label_value LIKE '%tm-runner-%' 
          THEN 'tm-runner-'
        WHEN resource_label_value LIKE '%tm-test-instance%' 
          THEN 'tm-test-instance'
        WHEN resource_label_value LIKE '%gitlab-temporary-gcp-image-%' 
          THEN 'gitlab-temporary-gcp-image-'
        WHEN resource_label_value LIKE '%sd-exporter%' 
          THEN 'sd-exporter'
        WHEN resource_label_value LIKE '%/bastion-%' 
          THEN 'bastion'
        WHEN resource_label_value LIKE '%/gitlab-qa-tunnel%' 
          THEN 'gitlab-qa-tunnel'
        ELSE resource_label_value
      END AS resource_label_value
    FROM {{ ref('prep_gcp_billing_resource_label') }}
  WHERE resource_label_key = 'runner_manager_name'

), full_path AS (

  SELECT
    project_id,
    full_path,
    MIN(usage_start_time) AS first_created_at,
    MAX(usage_start_time) AS last_updated_at,
    iff(row_number() over (partition by project_id order by last_updated_at desc,first_created_at desc) = 1, True, False) as most_recent
  FROM export
  GROUP BY 1, 2

), billing_base AS (

  SELECT
    DATE(export.usage_start_time)                                         AS day,
    export.project_id                                                     AS project_id,
    export.service_description                                            AS service,
    export.sku_description                                                AS sku_description,
    infra_labels.resource_label_value                                     AS infra_label,
    env_labels.resource_label_value                                       AS env_label,
    runner_labels.resource_label_value                                    AS runner_label,
    export.usage_unit                                                     AS usage_unit,
    export.pricing_unit                                                   AS pricing_unit,
    full_path.full_path                                                   AS full_path,
    SUM(export.usage_amount)                                              AS usage_amount,
    SUM(export.usage_amount_in_pricing_units)                             AS usage_amount_in_pricing_units,
    SUM(export.cost_before_credits)                                       AS cost_before_credits,
    SUM(export.net_cost)                                                  AS net_cost
  FROM export
  LEFT JOIN infra_labels
    ON export.source_primary_key = infra_labels.source_primary_key
  LEFT JOIN env_labels
    ON export.source_primary_key = env_labels.source_primary_key
  LEFT JOIN runner_labels
    ON export.source_primary_key = runner_labels.source_primary_key
  LEFT JOIN full_path
    ON export.project_id = full_path.project_id 
      AND DATE_TRUNC('day', export.usage_start_time) >= DATE_TRUNC('day', full_path.first_created_at) 
      AND DATE_TRUNC('day', export.usage_start_time) <= DATEADD('day', -1, DATE_TRUNC('day', full_path.last_updated_at))
  {{ dbt_utils.group_by(n=10) }}

)

SELECT
  billing_base.day                           AS day,
  COALESCE(billing_base.project_id, 'no_id') AS gcp_project_id,
  billing_base.service                       AS gcp_service_description,
  billing_base.sku_description               AS gcp_sku_description,
  billing_base.infra_label                   AS infra_label,
  billing_base.env_label                     AS env_label,
  billing_base.runner_label                  AS runner_label,
  billing_base.usage_unit,
  billing_base.pricing_unit,
  billing_base.full_path                     AS full_path,
  billing_base.usage_amount                  AS usage_amount,
  billing_base.usage_amount_in_pricing_units AS usage_amount_in_pricing_units,
  billing_base.cost_before_credits           AS cost_before_credits,
  billing_base.net_cost                      AS net_cost,
  billing_base.usage_amount                  AS usage_amount_in_standard_unit
FROM billing_base

