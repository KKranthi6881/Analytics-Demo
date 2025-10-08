current_completed_quarters_bookings_gross,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_growth,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_net_arr,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_new_logo,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_professional_services

  FROM scaffold_vp
  LEFT JOIN prior_quarter_bookings_vp
    ON scaffold_vp.report_role_value = prior_quarter_bookings_vp.report_role_value
  LEFT JOIN current_quarter_bookings_vp
    ON scaffold_vp.report_role_value = current_quarter_bookings_vp.report_role_value
  LEFT JOIN prior_quarter_targets_vp
    ON scaffold_vp.report_role_value = prior_quarter_targets_vp.report_role_value
  LEFT JOIN prior_quarter_and_earlier_targets_vp
    ON scaffold_vp.report_role_value = prior_quarter_and_earlier_targets_vp.report_role_value
  LEFT JOIN ytd_bookings_vp
    ON scaffold_vp.report_role_value = ytd_bookings_vp.report_role_value
  LEFT JOIN current_fiscal_year_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = current_fiscal_year_completed_quarters_bookings_vp.report_role_value
  LEFT JOIN prior_year_prior_quarter_bookings_vp
    ON scaffold_vp.report_role_value = prior_year_prior_quarter_bookings_vp.report_role_value
  LEFT JOIN prior_year_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = prior_year_completed_quarters_bookings_vp.report_role_value
  LEFT JOIN two_years_ago_prior_quarter_bookings_vp
    ON scaffold_vp.report_role_value = two_years_ago_prior_quarter_bookings_vp.report_role_value
  LEFT JOIN two_years_ago_current_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = two_years_ago_current_completed_quarters_bookings_vp.report_role_value
  WHERE 
    scaffold_vp.report_role_value IN ('AMER', 'EMEA', 'APJ', 'SMB')
    AND scaffold_vp.report_geo_pubsec_segment != 'AMER-PUBSEC'

),

joined_avp AS (

  SELECT 
    'report_role_level_2'                                                              AS report_role_level,
    scaffold_avp.report_role_value,
    scaffold_avp.report_geo_pubsec_segment,

    prior_quarter_bookings_avp.pq_churn,
    prior_quarter_bookings_avp.pq_gross_arr,
    prior_quarter_bookings_avp.pq_growth,
    prior_quarter_bookings_avp.pq_net_arr,
    prior_quarter_bookings_avp.pq_new_logo,
    prior_quarter_bookings_avp.pq_professional_services,

    current_quarter_bookings_avp.cq_churn,
    current_quarter_bookings_avp.cq_gross_arr,
    current_quarter_bookings_avp.cq_growth,
    current_quarter_bookings_avp.cq_net_arr,
    current_quarter_bookings_avp.cq_new_logo,
    current_quarter_bookings_avp.cq_professional_services,

    prior_quarter_targets_avp.pq_target_churn,
    prior_quarter_targets_avp.pq_target_gross,
    prior_quarter_targets_avp.pq_target_growth,
    prior_quarter_targets_avp.pq_target_net_arr,
    prior_quarter_targets_avp.pq_target_new_logo,
    prior_quarter_targets_avp.pq_target_professional_services,

    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_churn,
    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_gross,
    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_growth,
    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_net_arr,
    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_new_logo,
    prior_quarter_and_earlier_targets_avp.prior_quarter_and_earlier_target_professional_services,

    ytd_bookings_avp.ytd_bookings_churn,
    ytd_bookings_avp.ytd_bookings_gross,
    ytd_bookings_avp.ytd_bookings_growth,
    ytd_bookings_avp.ytd_bookings_net_arr,
    ytd_bookings_avp.ytd_bookings_new_logo,
    ytd_bookings_avp.ytd_bookings_professional_services,

    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_churn,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_gross,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_growth,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_net_arr,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_new_logo,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_professional_services,

    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_churn,
    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_gross,
    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_growth,
    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_net_arr,
    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_new_logo,
    prior_year_prior_quarter_bookings_avp.prior_year_pq_bookings_professional_services,

    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_churn,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_gross,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_growth,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_net_arr,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_new_logo,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_professional_services,

    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_churn,
    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_gross,
    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_growth,
    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_net_arr,
    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_new_logo,
    two_years_ago_prior_quarter_bookings_avp.two_years_ago_pq_bookings_professional_services,

    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_churn,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_gross,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_growth,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_net_arr,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_new_logo,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_professional_services

  FROM scaffold_avp
  LEFT JOIN prior_quarter_bookings_avp
    ON scaffold_avp.report_role_value = prior_quarter_bookings_avp.report_role_value
  LEFT JOIN current_quarter_bookings_avp
    ON scaffold_avp.report_role_value = current_quarter_bookings_avp.report_role_value
  LEFT JOIN prior_quarter_targets_avp
    ON scaffold_avp.report_role_value = prior_quarter_targets_avp.report_role_value
  LEFT JOIN prior_quarter_and_earlier_targets_avp
    ON scaffold_avp.report_role_value = prior_quarter_and_earlier_targets_avp.report_role_value
  LEFT JOIN ytd_bookings_avp
    ON scaffold_avp.report_role_value = ytd_bookings_avp.report_role_value
  LEFT JOIN current_fiscal_year_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = current_fiscal_year_completed_quarters_bookings_avp.report_role_value
  LEFT JOIN prior_year_prior_quarter_bookings_avp
    ON scaffold_avp.report_role_value = prior_year_prior_quarter_bookings_avp.report_role_value
  LEFT JOIN prior_year_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = prior_year_completed_quarters_bookings_avp.report_role_value
  LEFT JOIN two_years_ago_prior_quarter_bookings_avp
    ON scaffold_avp.report_role_value = two_years_ago_prior_quarter_bookings_avp.report_role_value
  LEFT JOIN two_years_ago_current_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = two_years_ago_current_completed_quarters_bookings_avp.report_role_value
  WHERE 
    scaffold_avp.report_role_value NOT LIKE 'SMB%'
    AND scaffold_avp.report_role_value NOT IN ('AMER', 'EMEA', 'APJ', 'PUBSEC', 'EMEA_RUS')
    AND scaffold_avp.report_geo_pubsec_segment NOT IN ('BDR', 'COMM', 'ENTG', 'GLOBAL', 'PUBSEC-PUBSEC', 'SDR', 'VP', 'Missing crm_user_geo_pubsec_segment')

),

unioned AS (

  SELECT * FROM joined_vp
  UNION
  SELECT * FROM joined_avp

)

SELECT *
FROM unioned