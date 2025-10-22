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

{% docs zendesk_processed_tickets_analyze_ticket %}
The result of AI analysis performed on the combined ticket content (ID, subject, description, and comments). This field contains the output from the `analyze_ticket` UDF which processes the ticket data to extract insights, categorize issues, or perform other AI-driven analysis. The analysis is run in production mode (`is_prod => TRUE`) only in the `PROD` environment, or if you force it. This is done to prevent the costs for AI processing.
{% enddocs %}

{% docs zendesk_processed_tickets_synced_at %}
Timestamp indicating when the ticket data was last synchronized from the Zendesk source system. This field is used for incremental processing to identify new or updated tickets that need to be processed.
{% enddocs %}