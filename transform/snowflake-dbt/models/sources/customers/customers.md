{% docs customers_db_customers_source %}

This model is the data from tap-postgres for the customers table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_leads_source %}

This model is the data from tap-postgres for the leads table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_license_seat_links_source %}

Self-managed EE instances will send seat link information to the customers portal on a daily basis. This model limits down to the last-updated record for each installation for each day. This information includes a count of active users and a maximum count of users historically in order to assist the true up process.

{% enddocs %}

{% docs customers_db_orders_source %}

This model is the data from tap-postgres for the orders table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_trials_source %}

This model is the data from tap-postgres for the trials table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_reconciliations_source %}

This model is the data from tap-postgres for the reconciliations table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_trial_histories_source %}

This model is the data from tap-postgres for the trial_histories table from customers.gitlab.com. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_license_versions_source %}

This table contains data from licenses versions in customers portal.

{% enddocs %}

{% docs customers_db_billing_account_memberships_source %}

This model is the data from tap-postgres for the customer billing account memberships table from customers.gitlab.com. It is used to represent customer memberships to Zuora Accounts. This model is essentially a join table between customers and billing_accounts and hence has a foreign_key `billing_account_id`. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_billing_accounts_source %}

This model is the data from tap-postgres for the customer billing accounts table from customers.gitlab.com. It is used to represent a Zuora Customer Account. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_cloud_activations_source %}

This model is the data from tap-postgres for the cloud activations table from customers.gitlab.com. It stores information about all the activation codes that were generated for Cloud licenses. Customers use this code after the installation of their GitLab instance. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_provisions_source %}

This model is the data from tap-postgres for the provisions table from customers.gitlab.com. It is used to track the provision of SM and SaaS subscriptions through its entire life cycle. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_billing_account_contacts_source %}

This model is the data from tap-postgres for the customer billing account contacts table from customers.gitlab.com. It is used to cache Zuora Contacts (namely Bill to and Sold to) related to a given Billing Account. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}

{% docs customers_db_consumer_wallets_source %}

Base category wallets for individual consumers

{% enddocs %}

{% docs customers_db_subscription_wallets_source %}

Subscription-level wallets that handle three types of credits (monthly commitment, one-time credits, and overage)

{% enddocs %}

{% docs customers_db_wallet_transactions_source %}

Records all credits and debits of GitLab Credits for each wallet, providing an audit trail of credit consumption

{% enddocs %}

{% docs customers_db_wallet_allocations_source %}

Detailed attribution showing how GitLab Credits are deducted from wallets against specific credits, enabling precise cost tracking

{% enddocs %}

{% docs customers_db_zuora_overage_records_source %}

Tracks overage records per subscription

{% enddocs %}

{% docs customers_db_zuora_overage_submissions_source %}

Tracks overage submissions sent to Zuora for billing processing. One `zuora_overage_submission` can contain multiple `zuora_overage_records` for different subscriptions

{% enddocs %}

{% docs wallet_id %}

Unique identifier for wallet

{% enddocs %}

{% docs consumer_id %}

Reference to consumer

{% enddocs %}

{% docs wallet_category %}

Wallet category

{% enddocs %}

{% docs wallet_balance %}

Current wallet balance

{% enddocs %}

{% docs wallet_transaction_id %}

Unique identifier for wallet transaction

{% enddocs %}

{% docs transaction_amount %}

Transaction amount

{% enddocs %}

{% docs transaction_category %}

Transaction category

{% enddocs %}

{% docs expires_at %}

Expiration timestamp

{% enddocs %}

{% docs wallet_type %}

Type of wallet (consumer or subscription)

{% enddocs %}

{% docs wallet_allocation_id %}

Unique identifier for wallet allocation

{% enddocs %}

{% docs debit_transaction_id %}

Reference to transaction

{% enddocs %}

{% docs credit_transaction_id %}

Reference to source transaction

{% enddocs %}

{% docs allocation_amount %}

Allocation amount

{% enddocs %}

{% docs zuora_overage_record_id %}

Unique identifier for Zuora overage record

{% enddocs %}

{% docs zuora_overage_submission_id_reference %}

Reference to zuora overage submission

{% enddocs %}

{% docs overage_quantity %}

Overage quantity

{% enddocs %}

{% docs committed_quantity %}

Committed quantity

{% enddocs %}

{% docs billing_month %}

Billing month

{% enddocs %}

{% docs overage_start_date %}

Start date of overage period

{% enddocs %}

{% docs overage_end_date %}

End date of overage period

{% enddocs %}

{% docs zuora_overage_record_unique_key %}

Unique key for Zuora deduplication

{% enddocs %}

{% docs zuora_overage_submission_id %}

Unique identifier for Zuora overage submission

{% enddocs %}

{% docs submitted_at %}

Timestamp when submitted

{% enddocs %}

{% docs completed_at %}

Timestamp when completed

{% enddocs %}

{% docs submission_record_count %}

Number of records in submission

{% enddocs %}

{% docs submission_file_size %}

Size of submission file

{% enddocs %}

{% docs zuora_submission_status %}

Status of the submission

{% enddocs %}

{% docs retry_count %}

Number of retry attempts

{% enddocs %}

{% docs check_import_status_url %}

URL to check import status

{% enddocs %}

{% docs import_status %}

Import status

{% enddocs %}

{% docs error_message %}

Error message if any

{% enddocs %}

{% docs zuora_response %}

Response from Zuora API

{% enddocs %}

{% docs customers_db_community_program_proxy_id_verifications_source %}

This model is the data from tap-postgres for the community_program_proxy_id_verifications table from customers.gitlab.com. This table tracks proxy ID verifications for community programs such as EDU, allowing monitoring of strategy program workflows and lead paths. The schema of the database is defined in [this ruby code](https://gitlab.com/gitlab-org/customers-gitlab-com/blob/master/db/schema.rb).

{% enddocs %}
