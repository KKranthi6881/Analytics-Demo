{% docs support_sla_met %}
This macro implements the `CASE WHEN` logic for Support SLAs, as [documented in the handbook](https://about.gitlab.com/support/#gitlab-support-service-levels).
{% enddocs %}

{% docs calculate_business_hours_from_calendar_duration %}
Converts calendar duration minutes to business hours equivalents using GitLab's Zendesk configuration for business hours, namely Pacific Time (Sun 15:00-23:59, Mon-Thu 00:00-23:59, Fri 00:00-17:00, Sat closed). Applies different conversion ratios based on ticket creation/resolution patterns: 
- weekday-only tickets use 1:1 ratio, 
- weekend patterns use lower ratios (6.7%-42% based on production data), and 
- duration-based fallbacks range from 65%-85%. 

Takes two parameters: duration_column (minutes) and created_at_column (timestamp).
Examples:

Ticket created Tuesday 9am PT, resolved Wednesday 2pm PT (1,740 minutes): Returns 1,740 minutes (100% ratio - weekday only)
Ticket created Friday 4pm PT, resolved Monday 10am PT (2,880 minutes): Returns ~1,210 minutes (42% ratio - Friday→Monday pattern)

{% enddocs %}
