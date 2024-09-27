{% docs zero_dollar_subscription_to_paid_subscription %}

Customers who require trial terms that fall outside of the standard are provisioned trial licenses under $0 subscriptions. When we receive usage data for the customer, it is associated with the $0 subscription instead of the customer's paid plan. This causes issues in health scoring and other business activities.

To appropriately reflect the customer's ARR during the trial, we will remap the $0 trial subscription to the appropriate paid plan using a manual mapping in a seed file.

{% enddocs %}