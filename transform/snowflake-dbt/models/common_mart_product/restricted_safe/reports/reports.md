{% docs rpt_license_billable_users_daily %}

**Description:**
This model provides a comprehensive view of license and billable users for GitLab Duo Pro, GitLab Duo Enterprise, and Enterprise Agile Planning add-ons across different data sources (Zuora, Seat Link, Service Ping, and Postgres Assignment tables for GitLab.com). It combines data to offer insights for Self-Managed, Dedicated and GitLab.com deployments, including daily license and billable user counts for GitLab.com Duo Pro and Duo Enterprise add-ons.

**Data Grain:**
- reporting_date
- dim_installation_id
- dim_namespace_id

**Filters Applied to Model:**
- Excludes records where both dim_installation_id and dim_namespace_id are NULL
- Includes data for GitLab Duo Pro, GitLab Duo Enterprise and Enterprise Agile Planning add-ons only

**Business Logic in this Model:**
1. Combines license user data from Zuora, Seat Link, Service Ping, and Postgres Assignment tables (for GitLab.com)
2. Includes billable user data from Seat Link and Service Ping and Postgres Assignment tables (for GitLab.com)
3. Handles both Self-Managed, Dedicated (using dim_installation_id) and GitLab.com (using dim_namespace_id) deployments
4. For Self-Managed instances, preserves data points from both Seat Link and Service Ping when available on the same day

**Other Comments:**
- This model **should not** be used to calculate the total number of billable or license seats across Self-Managed installations, as it will lead to overcounting if a single license key is used for multiple installations, as described [here](https://about.gitlab.com/pricing/licensing-faq/#multiple-instances)
- Self-Managed customers can apply their license key to multiple installations, resulting in the same number of purchased seats for every installation with the same license key applied. However, each of those installations may have a different number of assigned seats. Rather than summing purchased or assigned seats across installations (which would produce an incorrect result), the correct method is to pick one record for each customer. Generally, the preferred method is to pick the production installation.
- Some installations or namespaces may have NULL values, which are excluded from the final output.
- The model is intended for analyzing license and billable user counts at the installation or namespace level for GitLab Duo Pro, GitLab Duo Enterprise and Enterprise Agile Planning add-ons. It can be used to track license utilization, identify renewal risks, and identify upsell opportunities for these products.
- Currently, Enterprise Agile Planning does not have any assigned seats metrics instrumented. As the data for those starts flowing, they will be added to this table.

{% enddocs %}


{% docs rpt_user_request_crm_account_issue_epic %}

Aggregation of mart_user_request, which is at the issue/epic||link grain at the issue/epic||crm_account grain. This model connects customer account information with their associated issues and epics, allowing for analysis of customer requests and priorities across different dimensions. The model includes account metrics like ARR, growth scores, and priority calculations.

{% enddocs %}


{% docs rpt_user_request_issue_epic %}

This report model aggregates mart_user_request at the issue/epic level, combining data from potentially multiple linked customer accounts. It summarizes issue and epic information, prioritization scores, and customer context for product requests in the GitLab product. The model calculates priority metrics based on customer ARR impact, opportunity value, and growth/retention potential for each issue or epic. This report is used to prioritize product development efforts by providing visibility into which feature requests have the highest business impact.

{% enddocs %}


{% docs rpt_product_usage_health_score_account_calcs %}

This table calculates account-level scores for % of ARR reporting usage data, license utilization, User Engagement, SCM adoption, CI adoption, CD adoption, and Security Adoption. Its parent model, `rpt_product_usage_health_score` calculates these metrics at the installation/namespace-level. However, we need an installation/namespace-level with account-level metrics because in reporting, end users interact with instance specific scores and require flexibility to compare account scores against specific instances per account. This table also includes records of accounts that do not have any associated Service Ping data.

{% enddocs %}

{% docs rpt_product_usage_health_score_account_roll_up %}

Pulls from `rpt_product_usage_health_score_account_calcs`, reducing the granularity from one record per _installation/namespace_ and subscription per month to one record per _account_ per month. This table is the SSOT for Use Case Adoption scores in the Gainsight scorecard. The model includes aggregated usage metrics, weighted utilization scores, and color-coded health indicators.

{% enddocs %}

{% docs rpt_product_usage_health_score %}

**Description:** Use Case Adoption Scoring data. This model contains all Use Case Adoption Scores, the metrics that those scores are based on, and identifying fields for the Account, Subscription, and Instance. This model is used for Use Case Adoption reporting/analysis, Platform Value reporting/analysis, Data Coverage reporting/analysis, and populating Gainsight Scorecard values. 

**Data Grain:** 1 row of usage data per instance_identifier, per snapshot_month. That row of data will be from the ping with the greatest ping_created_at value in each given snapshot_month

- primary_key

**Filters Applied to Model:** 

- license_user_count <> 0
- greatest ping_created_at value for each instance_identifier per snapshot_month

**Business Logic in this Model:** 

- Each instance must be associated with a subscription and sending usage data in order to be included in this table
- More detail about Calculations, Thresholds and Methodology can be found on this [Handbook Page](https://about.gitlab.com/handbook/customer-success/product-usage-data/use-case-adoption/)
- If a usage metric is not available for any reason, the score that uses that Metric is set to null to prevent that instance from incorrectly being marked as Red


**Other Comments:** 

- Use Case Adoption Scores are calcualted for all instances showing in this table regardless of instance_type. For reporting and analysis the filter WHERE instance_type = 'Production' must be used for accurate results
- For subscriptions with multiple Production instances a primary instance will need to be selected. This is commonly done with a QUALIFY statement that chooses the Production instance with the highest billable_user_count per delivery_type, per dim_subscription_id_original. (QUALIFY ROW_NUMBER() OVER (PARTITION BY snapshot_month, dim_subscription_id_original, delivery_type ORDER BY billable_user_count desc nulls last, ping_created_at desc nulls last) = 1)
    - This is especially important when joining this table to mart_arr so that subscription ARR amounts are not counted multiple times
- When joining this table to mart_arr the join should be: ON arr_month = snapshot_month AND dim_subscription_id_original = dim_subscription_id_original AND product_delivery_type = delivery_type followed by the QUALIFY statement mentioned above
- If additional usage metrics are needed for analysis beyond the metrics in this table the PROD.common_mart_product.mart_product_usage_paid_user_metrics_monthly table can be joined using the primary_key field on both tables for a 1 to 1 match. 

{% enddocs %}

{% docs rpt_gainsight_metrics_monthly_paid_saas %}

**Description:** Joins SaaS GitLab.com Namespace Service Pings to a list of paid recurring SaaS GitLab.com subscriptions to limit to paying SaaS GitLab.com customers, and joins in seat/license data to calculate license utilization. The data from this table will be used for customer product insights. Most notably, this data is pumped into Gainsight and aggregated into customer health scores for use by TAMs.

**Data Grain:**
- Namespace
- Subscription
- Month

**Filters:**
- Only includes Service Ping metrics that have been added via the "wave" process.
- Only includes pings that have a license associated with them.
- Only includes recurring paid SaaS GitLab.com subscriptions

**Business Logic in this Model:**
- Hits Zuora tables related to charges and product rate plans to limit to paid SaaS customers with recurring subscriptions.

{% enddocs %}

{% docs rpt_gainsight_metrics_monthly_paid_self_managed %}

**Description:** Joins Self-Managed and Dedicated Service Pings to a list of paid Self-Managed and Dedicated subscriptions to limit to paying SM and Dedicated customers, joins in seat/license data to calculate license utilization. The data from this table will be used for customer product insights. Most notably, this data is pumped into Gainsight and aggregated into customer health scores for use by TAMs.

**Data Grain:**
- Installation
- Subscription
- Month

**Filters:**
- Only includes Service Ping metrics that have been added via the "wave" process.
- Only includes pings that have a license associated with them.
- Only includes pings that have a paid Self-Managed or Dedicated subscription associated with them.

**Business Logic in this Model:**
- Resolves a one-to-many relationship between installation and instance types by prioritizing production instances above other instance types
- Limits down to last ping of the month for each installation-subscription

{% enddocs %}
