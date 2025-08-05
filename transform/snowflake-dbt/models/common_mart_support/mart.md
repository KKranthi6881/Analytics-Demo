{% docs rpt_top_issues_by_arr %}

This report is at the issue grain and ranks issues in terms of the ARR represented by the accounts that mention those issues in Zendesk tickets.

The model identifies GitLab engineering issues (from gitlab-org projects) that are referenced in customer support tickets, 
then ranks them by the total ARR of customers who mentioned each issue. Only non-confidential issues are included in the final ranking.

Key filters applied:
- Only tickets from last 'ticket_lookback_days', (default 60) days
- Only tickets with gitlab-org issue tags
- Only active subscriptions for the current fiscal year
- Excludes confidential engineering issues

{% enddocs %}

{% docs rpt_tickets_per_engineer %}

Support engineer workload metrics captured at 6 daily snapshot intervals across global regions.
Provides comprehensive tracking of ticket assignment patterns, workload distribution, and engineer
productivity with precise time-based analysis for support operations management.

## Snapshot Schedule (Daily)
- **MORNING_APAC**: 10AM Brisbane (00:00 UTC)
- **EVENING_AMER**: 9PM Pacific (04:00 UTC)  
- **MORNING_EMEA**: 9AM Amsterdam (08:00 UTC)
- **MORNING_AMER**: 5AM Pacific (12:00 UTC)
- **EVENING_APAC**: 2AM Brisbane+1 (16:00 UTC)
- **EVENING_EMEA**: 9PM Amsterdam (20:00 UTC)

## Key Metrics Tracked
- **State Metrics**: Current workload composition (baseline + newly assigned = total active)
- **Activity Metrics**: Period-specific actions (assignments, closures, reassignments)
- **Breakdown Metrics**: Status, priority, and form categorization of active tickets

## Data Sources
- Assignment tracking via fct_support_ticket_field_history with IGNORE NULLS LAG functions
- Status changes and closure tracking from ticket field history audit trail
- Support engineer mapping from dim_support_user (GitLab email domains only)

{% enddocs %}
