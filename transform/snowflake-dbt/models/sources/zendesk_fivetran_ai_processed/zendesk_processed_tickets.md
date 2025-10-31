{% docs zendesk_processed_tickets %}

This model processes Zendesk tickets for AI analysis by filtering and preparing support ticket data from the past 3 years. The model focuses on closed/solved tickets from specific forms (self-managed, SaaS, emergencies, and dedicated) while excluding trial and free customer tickets.

**Key Features:**
- Incremental materialization with `ticket_id` as unique key
- Filters tickets from the last 3 years that are closed or solved
- Includes only tickets from specific forms: 
    - self-managed (`426148`)
    - SaaS (`334447`)
    - emergencies (`360001264259`)
    - dedicated (`4414917877650`)
- Excludes tickets with trial/free customer tags using comprehensive tag filtering
- Aggregates ticket comments and processes them through content cleaning
- Applies AI analysis via the `analyze_ticket` UDF

{% enddocs %}

{% docs zendesk_processed_tickets_ticket_id %}
Unique identifier for the Zendesk support ticket. This serves as the primary key for the model and links back to the original ticket in Zendesk.
{% enddocs %}

{% docs zendesk_processed_tickets_ticket_subject %}
The subject line of the support ticket as entered by the user. 
{% enddocs %}

{% docs zendesk_processed_tickets_ticket_description %}
The detailed description of the support ticket provided by the user when creating the ticket. 
{% enddocs %}

{% docs zendesk_processed_tickets_ai_processed_results %}
The result of AI analysis performed on the combined ticket content (ID, subject, description, and comments). This field contains the output from the `analyze_ticket` UDF which processes the ticket data to extract insights, categorize issues, or perform other AI-driven analysis. The analysis is run in production mode (`is_prod => TRUE`) only in the `PROD` environment, or if you force it. This is done to prevent the costs for AI processing.

The output format is:
1. `ticket_id`: from TICKET_ID field
1. `summary`: robust summary of the ticket subject, description and comments that provides key context about the customers situation and request
1. `features`: specific GitLab features impacted
1. `current_version`: Current version of GitLab mentioned
1. `source_version`: Source version of GitLab, if mentioned
1. `upgraded_versions`: List of versions the customer upgraded through, if mentioned
1. `issues`: technical problems, root causes, error details
1. `sentiment`: Frustrated/Concerned/Satisfied/Neutral
1. `sentiment_reason`: brief justification for the reason a sentiment category was selected
1. `severity`: Critical/High/Medium/Low
1. `secerity_reason`: brief business reason the severy category was selected
1. `status`: Resolved/Partially Resolved/Open/Unclear
1. `status_reason`: brief explanation for why the status category was selected
1. `trends`: recurring patterns, systemic issues identified
1. `issue_type`: primary issue classification: Product Bug/Performance Issue/Infrastructure Problem/Integration Issue/Security Issue/User Error/Documentation Gap/UI-UX Confusion/Feature Request/Training Need/Configuration Error/Setup Problem/Environment Issue/Migration Issue/Account-Billing/General Inquiry/Data Issue/Repository Problem/Other
1. `category`: primary GitLab product stage affected: Plan/Create/Verify/Package/Deploy/Monitor/Secure/Govern/Analytics/AI-powered/ModelOps/Infrastructure/Data Access/Production Engineering/Other
1. `product_group`: identify the specific GitLab product group responsible for the feature or component mentioned in the ticket based on GitLabs product. (e.g., pipeline execution, code review, runner, duo chat). If no specific product group can be determined, use: not applicable
1. `product_area`: Categorize ONLY if the customer issue clearly relates to one of these areas: Monetization/Security/AI/Platforms & Infrastructure/Core DevOps. Otherwise use: not applicabl

{% enddocs %}

{% docs zendesk_processed_tickets_synced_at %}
Timestamp indicating when the ticket data was last synchronized from the Zendesk source system. This field is used for incremental processing to identify new or updated tickets that need to be processed.
{% enddocs %}