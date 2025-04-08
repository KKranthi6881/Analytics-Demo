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
