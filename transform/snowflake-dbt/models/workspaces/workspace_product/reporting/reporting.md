{% docs wk_rpt_registration_website_page_view %}

This model tracks user interactions with GitLab's registration flow pages, capturing detailed page view information for each step of the registration process. It filters the main website page view fact table to include only specific URLs involved in the user registration and onboarding journey. The model includes comprehensive metadata about each page view, such as referrer information, session details, user context, and browser information. This incremental model supports funnel analysis of the registration flow, conversion optimization, and identification of drop-off points during the sign-up process.

{% enddocs %}


{% docs wk_experiment_event_entity_daily %}

This model aggregates daily event data for GitLab A/B experiments, tracking user interactions with different experiment variants. It combines structured event data specifically tagged with experiment context, providing metrics on user engagement by experiment name and variant. The model organizes events by namespace or experiment context key, enabling analysis at both the entity level and by experiment attributes. This workspace model supports experiment analysis, feature adoption tracking, and data-driven product development decisions.


{% enddocs %}
