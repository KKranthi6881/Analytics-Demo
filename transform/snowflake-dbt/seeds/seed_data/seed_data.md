{% docs internal_gitlab_namespaces %}

A manual list of top level namespace paths and ids that should be considered internal to GitLab.  There is, at this time, no system of record for this information.

{% enddocs %}

{% docs internal_gitlab_installations %}

A manual list of installations that should be considered internal to GitLab.  There is, at this time, no system of record for this information.

{% enddocs %}

{% docs snowplow_gitlab_context_columns_baseline %}

Baseline seed file containing pre-discovered Snowplow context columns and their metadata.
This seed provides the foundational dataset for the snowplow_gitlab_context_columns model,
eliminating the need for expensive discovery operations against historical data for known fields.
It enables discovery model to automatically detect truly new fields incrementally while maintaining performance optimization for established
context schemas and their fields.

{% enddocs %}

{% docs snowplow_gitlab_context_field_exclusions %}

Seed file containing fields to be excluded from Snowplow context flattening process.
This table defines which context fields should not be included in the automated 
flattening of Snowplow contexts, helping to control data processing scope and 
maintain performance by excluding unnecessary or problematic fields.

{% enddocs %}
