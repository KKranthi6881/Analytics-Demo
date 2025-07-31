{% docs mart_product_usage_paid_user_metrics_monthly_report_view %}

This table contains information to be queried via the Snowflake API from the Sales Systems team.
Detailed information on this use-case can be found on this [issue] (https://gitlab.com/gitlab-data/analytics/-/issues/15456).

{% enddocs %}

{% docs pump_sfdc_seat_utilization %}

This table joins Seat Link data for SM installations to `pump_gainsight_metrics_monthly_paid` for the purpose of showing the most recent license utilization data in SFDC.

{% enddocs %}

{% docs mart_product_usage_paid_user_metrics_monthly %}
This table unions the sets of all Self-Managed and SaaS **paid users**. The data from this table will be used for Customer Product Insights.

The grain of this table is subscription per namespace || uuid-hostname per month.

The join to `dim_subscription_snapshot_bottom_up` uses a datediff of -1 day so that the `subscription_status` reflects the position at the end of the previous month. This avoids the situation where a subscription expires on the last day of the month and new one begins on the 1st of the next month meaning the join produces a NULL.

Information on the Enterprise Dimensional Model can be found in the [handbook](https://handbook.gitlab.com/handbook/enterprise-data/platform/edw/)

Importantly, Gainsight uses the `primary_key` value to know which records to update, so we should not do anything that would change those values without notifying the CS Ops team first.

{% enddocs %}