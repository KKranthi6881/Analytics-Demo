{% docs zendesk_fivetran_organization_source %}
This table contains information about organizations in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_satisfaction_rating_source %}
This table contains information about satisfaction ratings in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_sla_policy_history_source %}
This table contains historical information about SLA policies in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_sla_policy_metric_history_source %}
This table contains historical information about SLA policy metrics in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_ticket_source %}
This table contains information about tickets in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_ticket_comment_source %}
This table contains comments related to each ticket.
{% enddocs %}

{% docs zendesk_fivetran_ticket_field_history_source %}
This table contains information about ticket field history for tickets in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_ticket_form_history_source %}
This table contains historical information about ticket forms in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_ticket_sla_policy_source %}
This table contains information about SLA policies applied to tickets in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_ticket_tag_source %}
This table contains information about ticket tags in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_user_source %}
This table contains information about users in Zendesk.
{% enddocs %}

{% docs zendesk_fivetran_schedule_source %}
Table containing schedule information
{% enddocs %}

{% docs zendesk_fivetran_schedule_holiday_source %}
Table containing holiday information for schedules
{% enddocs %}

{% docs zendesk_fivetran_ticket_schedule_source %}
Table containing the relationship between tickets and schedules
{% enddocs %}

{% docs zendesk_fivetran_user_tag_source %}
Table containing tags for each Zendesk user
{% enddocs %}

{% docs zendesk_fivetran_organization_tag_source %}
Table containing tags for each Zendesk organization
{% enddocs %}

{% docs resolution_codes_other_description %}
The resolution code selected by the customer support agent describing other reasons for ticket resolution. 
{% enddocs %}

{% docs saas_account_resolution_codes %}
Predefined resolution codes for SaaS accounts.
{% enddocs %}

{% docs zendesk_fivetran_ticket_custom_field_source %}
This table contains the definitions and metadata for custom fields that can be applied to Zendesk tickets. For the legacy custom fields migration, this source model includes only the essential columns needed: field ID, title for identification, and active status for filtering. The full Fivetran table contains additional metadata like field types, validation rules, and portal settings that are not required for the legacy table recreation.
{% enddocs %}

{% docs zendesk_fivetran_ticket_field_option_source %}
This table contains the available options for dropdown and multi-select custom fields. Each row represents one selectable option for a tagger or multiselect custom field, including both the display name shown to users and the internal value stored in the system. Only custom fields of type 'tagger' or 'multiselect' will have entries in this table, as text and numeric fields don't have predefined options.
{% enddocs %}