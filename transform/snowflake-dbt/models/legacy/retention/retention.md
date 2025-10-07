{% docs current_arr_segmentation_all_levels %}
This model recognizes that there are three levels of analysis: Zuora Subscription, SFDC Account, and SFDC Ultimate Parent Account. It calculates the MRR for the most recent completed month for which a customer was active. We use the MRR value to calculate ARR. Finally, we use ARR to segment into four categories. We also rank ARR to create a customer rank.

{% enddocs %}

{% docs mrr_totals_levelled %}

This model extends `zuora_mrr_totals` by joining it to SFDC account data through `zuora_account`'s `crm_id` value.  From the account, we get the ultimate parent account information. It now holds details for _every_ level of analysis, including cohort months and cohort quarters for each level and product information.

We want to guarantee that each subscription has a linked SFDC account. Every zuora subscription is linked to a SFDC account through the `crm_id`. This is done in the CTE `initial_join_to_sfdc`. The `LEFT JOIN` can potentially return a null value for the column `sfdc_account_id_int`. SFDC accounts can be deleted/merged, see the doc [here](https://help.salesforce.com/articleView?id=000320023&language=en_US&type=1&mode=1) and hence filtered out from our model `sfdc_accounts_xf`. In this case, the `LEFT JOIN` will return `NULL` values for `sfdc_account_id_int`.  

For the subscriptions that fail to be joined with `sfdc_accounts_xf` in the CTE `initial_join_to_sfdc` because they were referencing a deleted SFDC account, we use the model `sfdc_deleted_accounts` that stores all deleted SFDC accounts and a `sfdc_master_record_id` which is the SFDC account they were merged to. We get this SFDC master record as the SFDC account linked to the subscription.

All retention analyses start at this table.

{% enddocs %}

{% docs retention_reasons_for_retention %}
This model is based on the principles for retention outlined in the zuora_subscription analysis but comparing product category and number of units. The notable difference from previous versions of this analysis is that we are using the principles of subscription lineage, instead of the oldest subscription in cohort value.
{% enddocs %}
