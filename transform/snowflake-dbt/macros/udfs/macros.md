{% docs zendesk_analyze_ticket %}

# ZENDESK_ANALYZE_TICKET

Analyzes support tickets using Snowflake Cortex Complete (Claude) to extract structured insights and classify ticket attributes.

## Function Signature

```sql
ZENDESK_ANALYZE_TICKET(
    comments   STRING,
    is_prod    BOOLEAN DEFAULT FALSE,
    model_name STRING  DEFAULT 'claude-4-sonnet'
)
RETURNS VARIANT
```

## Parameters

- **comments** (STRING, required): Support ticket content including subject, description, and comments
- **is_prod** (BOOLEAN, optional): Toggle between production (calls `CORTEX_COMPLETE`) and test mode (returns dummy data). Default: `FALSE`
- **model_name** (STRING, optional): Cortex model to use. Default: `'claude-4-sonnet'`

## Returns

JSON array containing analyzed ticket objects with the following fields:

| Field | Description |
|-------|-------------|
| `ticket_id` | Ticket identifier |
| `summary` | Comprehensive ticket context and customer situation |
| `features` | GitLab features impacted |
| `version` | GitLab versions mentioned |
| `issues` | Technical problems and root causes |
| `sentiment` | Customer sentiment (frustrated/concerned/satisfied/neutral) with justification |
| `severity` | Impact level (Critical/High/Medium/Low) with reasoning |
| `status` | Resolution state (Resolved/Partially Resolved/Open/Unclear) |
| `category` | GitLab product stage (Plan/Create/Verify/Package/Deploy/Monitor/Secure/Govern/Analytics/AI-powered/ModelOps/Infrastructure/Other) |
| `trends` | Recurring patterns or systemic issues |
| `issue_type` | Primary classification (Product Bug/Performance Issue/Integration Issue/Security Issue/Feature Request/Configuration Error, etc.) |
| `product_group` | Specific GitLab product group responsible |
| `product_area` | High-level area (Monetization/Security/AI/Platforms & Infrastructure/Core DevOps) |

## Privacy

Automatically masks all personally identifiable information (PII) including names, emails, and IP addresses with `[MASKED]` tags.

## Usage Example

```sql
-- Production mode
SELECT ZENDESK_ANALYZE_TICKET(ticket_comments, TRUE, 'claude-4-sonnet') 
FROM support_tickets;

-- Test mode
SELECT ZENDESK_ANALYZE_TICKET(ticket_comments) 
FROM support_tickets 
LIMIT 1;
```

{% enddocs %}

{% docs zendesk_clean_content %}

# ZENDESK_CLEAN_CONTENT

Sanitizes support ticket text by removing personally identifiable information (PII), system paths, and noise patterns to prepare content for analysis.

## Function Signature

```sql
ZENDESK_CLEAN_CONTENT(content_text STRING)
RETURNS STRING
```

## Parameters

- **content_text** (STRING, required): Raw text content to be cleaned

## Returns

Sanitized string with PII and noise removed.

## Cleaning Operations

The function performs the following transformations:

1. **Removes email signatures and company info**
   - German signatures (`Viele Grüße...`)
   - Company legal details (`Gesellschaft:...`)
   - GitLab support signatures (`Best Regards, GitLab Support...`)
   - Git commit references (`main: --...`)

2. **Masks system paths**
   - GitLab Rails paths → `[PATH]`
   - Ruby file paths with line numbers → `[PATH]`

3. **Masks long numeric IDs**
   - Numbers with 11+ digits → `[ID]`

4. **Removes URLs**
   - HTTP/HTTPS links
   - www URLs

5. **Normalizes whitespace**
   - Collapses multiple spaces into single space
   - Trims leading/trailing whitespace

## Usage Example

```sql
-- Clean individual ticket content
SELECT ZENDESK_CLEAN_CONTENT(ticket_description) AS cleaned_text
FROM support_tickets;

-- Use in data pipeline
SELECT 
    ticket_id,
    ZENDESK_CLEAN_CONTENT(comments) AS sanitized_comments
FROM raw_tickets;
```

## Notes

- All regex operations are case-insensitive
- Preserves general content structure while removing sensitive data
- Designed specifically for `GitLab` support ticket content

{% enddocs %}

{% docs crc32 %}

UDF stands for User-defined functions. They let you extend the system to perform operations that are not available through the built-in, system-defined functions provided by Snowflake. Snowflake currently supports two types of UDFs: SQL and JavaScript.

This runs 32-bit cyclic redundancy check.  This is required because the Flipper gem's feature flag makes rollouts based on CRC32.
{% enddocs %}

{% docs create_udfs %}
UDF stands for User-defined functions. They let you extend the system to perform operations that are not available through the built-in, system-defined functions provided by Snowflake. Snowflake currently supports two types of UDFs: SQL and JavaScript.

This macro is inspired by [this discourse post](https://discourse.getdbt.com/t/using-dbt-to-manage-user-defined-functions-redshift/18) on using dbt to manager UDFs.
{% enddocs %}

{% docs get_database_name %}
Builds environment-specific database names for Snowflake objects.

* Notes

- Automatically trims whitespace from database names
- Prevents database name collisions across environments
- Commonly used with `env_var()` for database configuration
{% enddocs %}

{% docs regexp_substr_to_array %}
UDF stands for User-defined functions. They let you extend the system to perform operations that are not available through the built-in, system-defined functions provided by Snowflake. Snowflake currently supports two types of UDFs: SQL and JavaScript.

This UDF returns the all substrings that match a regular expression in an array  ("regex_text") within a string ("input_text") If no match is found, returns an empty array.
{% enddocs %}

{% docs sfdc_id_15_to_18 %}
UDF stands for User-defined functions. They let you extend the system to perform operations that are not available through the built-in, system-defined functions provided by Snowflake. Snowflake currently supports two types of UDFs: SQL and JavaScript.

This converts SFDC account ids that are 15 characters long to 18 characters.
{% enddocs %}


{% docs schema_exists %}
A dbt macro that checks whether a specified schema exists within a Snowflake database.

**Signature**

```
schema_exists(database_name, schema_name)
```

**Parameters**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `database_name` | string | Yes | The name of the database to check within |
| `schema_name` | string | Yes | The name of the schema to verify |

**Returns**

- **Type:** `boolean`
- **Values:**
  - `true` - Schema exists in the specified database
  - `false` - Schema does not exist or query execution failed
{% enddocs %}
