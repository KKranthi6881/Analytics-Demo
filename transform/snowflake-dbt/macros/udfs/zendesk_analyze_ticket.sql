{% macro zendesk_analyze_ticket() %}

{%- set production_targets = production_targets() -%}
{%- set db_prep = env_var("SNOWFLAKE_PREP_DATABASE") -%}
{%- set db_prod = env_var("SNOWFLAKE_PROD_DATABASE") -%}
{%- set production_databases = [db_prod] -%}
{%- set target_schema_name = "COMMON_PREP" -%}
{%- set function_name = "ZENDESK_ANALYZE_TICKET" -%}
{%- set is_production = target.name in production_targets -%}
{{ log("production_targets: " ~ production_targets | trim, info=True) }}
{% for db in production_databases %}

    {%- set db_name = get_database_name(db, is_production) -%}
    {{ log("db: " ~ db | trim, info=True) }}
    {{ log("target.name: " ~ target | trim, info=True) }}
    {{ log("is_production: " ~ is_production, info=True) }}
    {{ log("db_name: " ~ db_name, info=True) }}

    CREATE OR REPLACE FUNCTION "{{ db_name }}".{{target_schema_name}}.{{ function_name }}(
    comments   VARCHAR,
    is_prod    BOOLEAN DEFAULT FALSE,
    model_name VARCHAR DEFAULT 'claude-4-sonnet')
    RETURNS VARIANT
    LANGUAGE SQL
    COMMENT = 'Analyzes support tickets using Cortex Complete with prompt rules and returns a JSON object'
    AS
    $$
        IFF(
            is_prod = TRUE,
            ----------------------------------------------
            -- PRODUCTION MODE: Call Snowflake Cortex
            ----------------------------------------------
            TO_VARIANT(
                SNOWFLAKE.CORTEX.COMPLETE(
                    model_name, --'claude-4-sonnet',
                    ARRAY_CONSTRUCT(
                        OBJECT_CONSTRUCT(
                            'role', 'user',
                            'content', CONCAT(
                                'Analyze these support tickets. PRIVACY CRITICAL: Remove ALL personal info. Remove any names, emails, IP addresses or personal identifiable data in the text. When necessary replace it with a generic term such as customer / support agent / support manager / account team / etc..
Return ONLY a JSON array with one object for each ticket. Do not include any text before or after the JSON array. Each JSON object must follow this structure:

ticket_id: [from TICKET_ID field]
summary: [robust summary of the ticket subject, description and comments that provides key context about the customers situation and request]
features: [specific GitLab features impacted]
current_version: [Current version of GitLab mentioned],
source_version: [Source version of GitLab, if mentioned],
upgraded_versions: [List of versions the customer upgraded through, if mentioned],
issues: [technical problems, root causes, error details]
sentiment: [Frustrated/Concerned/Satisfied/Neutral]
sentiment_reason: [brief justification for the reason a sentiment category was selected]
severity: [Critical/High/Medium/Low]
severity_reason: [REQUIRED - brief business reason why this severity category was selected. Consider impact, urgency, and business consequences]
status: [Resolved/Partially Resolved/Open/Unclear]
status_reason: [brief explanation for why the status category was selected]
trends: [recurring patterns, systemic issues identified]
issue_type: [primary issue classification: Product Bug/Performance Issue/Infrastructure Problem/Integration Issue/Security Issue/User Error/Documentation Gap/UI-UX Confusion/Feature Request/Training Need/Configuration Error/Setup Problem/Environment Issue/Migration Issue/Account-Billing/General Inquiry/Data Issue/Repository Problem/Other]
category: [primary GitLab product stage affected: Plan/Create/Verify/Package/Deploy/Monitor/Secure/Govern/Analytics/AI-powered/ModelOps/Infrastructure/Data Access/Production Engineering/Other]
product_group: [identify the specific GitLab product group responsible for the feature or component mentioned in the ticket based on GitLabs product. (e.g., pipeline execution, code review, runner, duo chat). If no specific product group can be determined, use: not applicable]
product_area: [Categorize ONLY if the customer issue clearly relates to one of these areas: Monetization/Security/AI/Platforms & Infrastructure/Core DevOps. Otherwise use: not applicable

Process all tickets in this batch:',
                                comments
                            )
                        )
                    ),
                    PARSE_JSON('{"temperature": 0.7, "max_tokens": 8192}')
                )
            ),
            ----------------------------------------------
            -- TEST MODE: Return dummy response
            ----------------------------------------------
            PARSE_JSON(CONCAT('{
               "choices": [{
                   "messages": "[{\\"ticket_id\\": \\"TEST-12345\\", \\"summary\\": \\"Test ticket analysis - This is a dummy response for testing purposes\\", \\"features\\": [\\"Test Feature 1\\", \\"Test Feature 2\\", \\"CI/CD Pipeline\\"], \\"version\\": \\"16.5.0, 16.6.0\\", \\"issues\\": [\\"Test issue 1: Sample error description\\"], \\"sentiment\\": \\"neutral - test data\\", \\"severity\\": \\"Medium - test ticket\\", \\"status\\": \\"Open - dummy status\\", \\"category\\": \\"Other\\", \\"trends\\": [\\"Test pattern 1\\"], \\"issue_type\\": \\"General Inquiry\\", \\"product_group\\": \\"other\\"}]"
               }],
               "created": ', DATEDIFF('sec', '1970-01-01', CURRENT_TIMESTAMP()), ',
               "model": "test-mode",
               "usage": {
                   "completion_tokens": 100,
                   "prompt_tokens": 50,
                   "total_tokens": 150
               }
           }'))
        )
    $$;


    {% endfor %}
{% endmacro %}

