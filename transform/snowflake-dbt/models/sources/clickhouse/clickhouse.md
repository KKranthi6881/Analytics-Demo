{% docs clickhouse_usage_billing_enriched_source %}

Usage billing data from ClickHouse Production, enriched with Zuora subscription information to connect usage events to customers and their billing accounts

{% enddocs %}

{% docs consumer_ids %}

Array of consumer identifiers associated with the usage event. Currently, each event is linked to only one consumer_id, but this array structure supports future scenarios where multiple consumer_ids may be associated with a single event

{% enddocs %}

{% docs consumer_ids_key %}

Unique identifier for a consumer entity A consumer represents a user's entitlement within a specific namespace/subscription. Each consumer has a 1:1 relationship with both a user and a subscription, meaning a single user can have multiple consumer_ids if they belong to multiple namespaces Each consumer receives their own monthly credit allocation

{% enddocs %}

{% docs enriched_at %}

Timestamp when the data was enriched with additional metadata

{% enddocs %}

{% docs enrichment_version %}

Version of the enrichment process used to process this data

{% enddocs %}

{% docs gitlab_units %}

The standardized consumption currency used across GitLab's usage-based products (as of September 26, 2025). GitLab Credits represent a shared pool of resources that customers can allocate across various usage-based features and services

{% enddocs %}

{% docs metadata %}

Additional metadata associated with the event in JSON format

{% enddocs %}

{% docs usage_quantity %}

Usage quantity for the event

{% enddocs %}

{% docs realm %}

Deployment realm where the event occurred

{% enddocs %}

{% docs event_timestamp %}

Timestamp when the event occurred

{% enddocs %}

{% docs zuora_account_number %}

Zuora billing account number associated with the usage

{% enddocs %}

{% docs zuora_subscription_id %}

Zuora subscription identifier

{% enddocs %}

{% docs zuora_subscription_name %}

Zuora subscription name

{% enddocs %}

{% docs entitlements %}

Consumer entitlements data

{% enddocs %}

{% docs partition_date %}

Date partition for the data

{% enddocs %}

{% docs billing_entity_type %}

The type of billing entity associated with this usage event

**Current Values:**
- `Subscription`: Usage from users with active subscriptions

**Future Values (planned):**
- `Trial`: Usage from users in trial periods
- `Free`: Usage from free tier users
- Additional entity types as billing models expand

This field enables differentiation between different billing models and user tiers
for usage tracking and analysis

{% enddocs %}

{% docs billing_entity_id %}

The unique identifier for the billing entity referenced in `billing_entity_type`
          
**Current Usage:**
- When `billing_entity_type = 'Subscription'`: Contains the subscription identifier (e.g., "A-123456")

{% enddocs %}