{% macro analyze_ticket() %}

{%- set production_targets = production_targets() -%}
{%- set db_prep = env_var("SNOWFLAKE_PREP_DATABASE") -%}
{%- set db_prod = env_var("SNOWFLAKE_PROD_DATABASE") -%}
{%- set production_databases = [db_prep] -%}
{%- set target_schema_name = "ZENDESK_FIVETRAN_AI_PROCESSED" -%}
{%- set function_name = "ANALYZE_TICKET" -%}

{% for db in production_databases %}
    {%- if target.name in production_targets -%}

    CREATE OR REPLACE FUNCTION "{{ db | trim }}".{{ target_schema_name }}.{{ function_name }}(
    comments   VARCHAR,
    is_prod    BOOLEAN DEFAULT FALSE,
    model_name VARCHAR  DEFAULT 'claude-4-sonnet'
    )

    {%- else -%}

    CREATE OR REPLACE FUNCTION "{{ target.database | trim }}_{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(
    comments   VARCHAR,
    is_prod    BOOLEAN DEFAULT FALSE,
    model_name VARCHAR  DEFAULT 'claude-4-sonnet'
    )

    {% endif %}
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
                                'Analyze these support tickets. PRIVACY CRITICAL: Remove ALL personal info. Remove any names, emails, IP addresses or personal identifiable data you might encounter in the text and replace it with a tag [MASKED].

    Return ONLY a JSON array with one object for each ticket. Do not include any text before or after the JSON array. Each JSON object must follow this structure:
    * ticket_id: [from TICKET_ID field]
    * summary: [Robust summary of the ticket subject, description and comments that provides key context about the customers situation and request]
    * features: [specific GitLab features impacted]
    * version: [Versions of Gitlab mentioned separated by comma]
    * issues: [technical problems, root causes, error details]
    * sentiment: [frustrated/concerned/satisfied/neutral + brief justification]
    * severity: [Critical/High/Medium/Low + business impact reasoning]
    * status: [Resolved/Partially Resolved/Open/Unclear + explanation]
    * category: [primary GitLab product stage affected: Plan/Create/Verify/Package/Deploy/Monitor/Secure/Govern/Analytics/AI-powered/ModelOps/Infrastructure/Data Access/Production Engineering/Other]
    * trends: [recurring patterns, systemic issues identified]
    * issue_type: [primary issue classification: Product Bug/Performance Issue/Infrastructure Problem/Integration Issue/Security Issue/User Error/Documentation Gap/UI-UX Confusion/Feature Request/Training Need/Configuration Error/Setup Problem/Environment Issue/Migration Issue/Account-Billing/General Inquiry/Data Issue/Repository Problem/Other]
    * product_group: [Identify the specific GitLab product group responsible for the feature or component mentioned in the ticket based on GitLabs product. (e.g., pipeline execution, code review, runner, duo chat). If no specific product group can be determined, use: not applicable]
    * product_area: [Categorize ONLY if the customer issue clearly relates to one of these areas: Monetization/Security/AI/Platforms & Infrastructure/Core DevOps. Otherwise use: not applicable

    Process all tickets in this batch',
                                ': ',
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
            PARSE_JSON('{
               "choices": [{
                   "messages": "[{\\"ticket_id\\": \\"TEST-12345\\", \\"summary\\": \\"Test ticket analysis - This is a dummy response for testing purposes\\", \\"features\\": [\\"Test Feature 1\\", \\"Test Feature 2\\", \\"CI/CD Pipeline\\"], \\"version\\": \\"16.5.0, 16.6.0\\", \\"issues\\": [\\"Test issue 1: Sample error description\\"], \\"sentiment\\": \\"neutral - test data\\", \\"severity\\": \\"Medium - test ticket\\", \\"status\\": \\"Open - dummy status\\", \\"category\\": \\"Other\\", \\"trends\\": [\\"Test pattern 1\\"], \\"issue_type\\": \\"General Inquiry\\", \\"product_group\\": \\"other\\"}]"
               }],
               "created": 1234567890,
               "model": "test-mode",
               "usage": {
                   "completion_tokens": 100,
                   "prompt_tokens": 50,
                   "total_tokens": 150
               }
           }')
        )
    $$;

    {%- if target.name in production_targets -%}

    GRANT USAGE ON FUNCTION "{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(VARCHAR, BOOLEAN, VARCHAR) TO ROLE TRANSFORMER;

    {%- else -%}

    GRANT USAGE ON FUNCTION "{{ target.database | trim }}_{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(VARCHAR, BOOLEAN, VARCHAR) TO ROLE TRANSFORMER;

    {%- endif -%}

    {% endfor %}
{% endmacro %}

