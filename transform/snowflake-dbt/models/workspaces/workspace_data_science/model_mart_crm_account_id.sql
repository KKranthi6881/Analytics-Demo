{{ config(
     materialized = "table"
) }}


WITH 

pte_latest_date AS (

    SELECT MAX(score_date) AS latest_score_date
    FROM {{ ref('pte_scores_source') }}

), ptc_latest_date AS (

    SELECT MAX(score_date) AS latest_score_date
    FROM {{ ref('ptc_scores_source') }}

), icp_successful_latest_date AS (

    SELECT MAX(score_date) AS latest_score_date
    FROM {{ ref('icp_successful_accounts_scores_source') }}
                 
), icp_paid_latest_date AS (

    SELECT MAX(score_date) AS latest_score_date
    FROM {{ ref('icp_paid_accounts_scores_source') }}

), icp_lead_latest_date AS (

    SELECT MAX(score_date) AS latest_score_date
    FROM {{ ref('icp_lead_accounts_scores_source') }}

), pte AS (

    SELECT
      crm_account_id,
      score_date AS pte_score_date,
      score AS pte_score,
      score_group AS pte_score_group,
      (score - AVG(score) OVER (PARTITION BY score_date)) / STDDEV(score) OVER (PARTITION BY score_date) AS pte_distance, -- (SCORE / AVERAGE SCORE FOR THAT DATE) / (STDEV FOR THAT DATE)
      insights AS pte_insights,
      uptier_likely AS pte_uptier_likely,
    FROM {{ ref('pte_scores_source') }}
    WHERE score_date = (SELECT latest_score_date FROM pte_latest_date)

), ptc AS (

     SELECT
      crm_account_id,
      score_date AS ptc_score_date,
      score AS ptc_score,
      score_group AS ptc_score_group,
      AVG(score) OVER (PARTITION BY score_date ORDER BY score_date ) AS avg_ptc_score,
      STDDEV(score) OVER (PARTITION BY score_date ORDER BY score_date ) AS stdev_ptc_score,
      (score - AVG(score) OVER (PARTITION BY score_date)) / STDDEV(score) OVER (PARTITION BY score_date) AS ptc_distance, -- (SCORE / AVERAGE SCORE FOR THAT DATE) / (STDEV FOR THAT DATE)
      insights AS ptc_insights,
      downtier_likely AS ptc_downtier_likely,
      renewal_date
    FROM {{ ref('ptc_scores_source') }}
    WHERE score_date = (SELECT latest_score_date FROM ptc_latest_date)

)

SELECT
  COALESCE(a.crm_account_id, b.crm_account_id) AS crm_account_id,
  a.pte_score_date,
  a.pte_score,
  CASE
    WHEN a.pte_score_group = 5 AND b.ptc_score_group = 1 AND a.pte_distance < b.ptc_distance
      THEN 4
    ELSE a.pte_score_group
  END AS pte_stars,
  a.pte_insights,
  a.pte_uptier_likely,
  b.ptc_score_date,
  b.ptc_score,
  CASE
    WHEN a.pte_score_group = 5 AND b.ptc_score_group = 1 AND a.pte_distance >= b.ptc_distance
      THEN 2
    ELSE b.ptc_score_group
  END AS ptc_stars,
  b.ptc_insights,
  b.ptc_downtier_likely,
  b.renewal_date,
 FROM pte a
 FULL OUTER JOIN ptc b
   ON  a.crm_account_id = b.crm_account_id
