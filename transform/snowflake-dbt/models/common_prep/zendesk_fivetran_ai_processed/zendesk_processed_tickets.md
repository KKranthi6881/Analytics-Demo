{% docs prep_zendesk_processed_tickets %}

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

{% docs prep_zendesk_processed_tickets_ticket_id %}
Unique identifier for the Zendesk support ticket. This serves as the primary key for the model and links back to the original ticket in Zendesk.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_summary %}
AI-generated robust summary of the ticket subject, description and comments that provides key context about the
customer's situation and request.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_features %}
AI-identified specific GitLab features that are impacted or mentioned in the ticket.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_current_version %}
Current version of GitLab mentioned in the ticket, as identified by AI analysis.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_source_version %}
Source version of GitLab mentioned in the ticket, typically relevant for upgrade scenarios.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_upgraded_versions %}
List of GitLab versions the customer upgraded through, if mentioned in the ticket.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_issues %}
AI-identified technical problems, root causes, and error details from the ticket content.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_sentiment %}
AI-classified customer sentiment from the ticket. Possible values: Frustrated, Concerned, Satisfied, Neutral.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_sentiment_reason %}
Brief AI-generated justification for why a particular sentiment category was selected.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_severity %}
AI-classified severity level of the issue. Possible values: Critical, High, Medium, Low.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_severity_reason %}
Brief AI-generated business reason explaining why a particular severity category was selected.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_status %}
AI-classified resolution status of the ticket. Possible values: Resolved, Partially Resolved, Open, Unclear.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_status_reason %}
Brief AI-generated explanation for why a particular status category was selected.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_trends %}
AI-identified recurring patterns and systemic issues from the ticket content.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_issue_type %}
AI-classified primary issue type. Possible values: Product Bug, Performance Issue, Infrastructure Problem, Integration
Issue, Security Issue, User Error, Documentation Gap, UI-UX Confusion, Feature Request, Training Need, Configuration
Error, Setup Problem, Environment Issue, Migration Issue, Account-Billing, General Inquiry, Data Issue, Repository
Problem, Other.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_category %}
AI-classified primary GitLab product stage affected. Possible values: Plan, Create, Verify, Package, Deploy, Monitor,
Secure, Govern, Analytics, AI-powered, ModelOps, Infrastructure, Data Access, Production Engineering, Other.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_product_group %}
AI-identified specific GitLab product group responsible for the feature or component mentioned in the ticket (e.g.,
pipeline execution, code review, runner, duo chat). Returns "not applicable" if no specific product group can be
determined.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_ai_inspected_product_area %}
AI-classified product area, categorized only if the customer issue clearly relates to one of these areas: Monetization,
Security, AI, Platforms & Infrastructure, Core DevOps. Otherwise, returns "not applicable".
{% enddocs %}

{% docs prep_zendesk_processed_tickets_model_name %}
The AI model used for processing the ticket content (e.g., GPT model version).
{% enddocs %}

{% docs prep_zendesk_processed_tickets_completion_tokens %}
Number of tokens used in the AI model's completion/response for this ticket analysis.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_prompt_tokens %}
Number of tokens used in the prompt sent to the AI model for this ticket analysis.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_total_tokens %}
Total number of tokens (prompt + completion) used for this ticket's AI analysis.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_created_at %}
Timestamp when the AI analysis was created/processed, converted from Unix timestamp.
{% enddocs %}

{% docs prep_zendesk_processed_tickets_synced_at %}
Timestamp indicating when the ticket data was last synchronized from the Zendesk source system. This field is used for incremental processing to identify new or updated tickets that need to be processed.
{% enddocs %}