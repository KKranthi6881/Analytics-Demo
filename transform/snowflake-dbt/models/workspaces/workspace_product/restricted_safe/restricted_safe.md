{% docs wk_rpt_first_order_product_change_impact %}

**Description:**

Model to look at the _directional_ impact of product changes on first orders

**Data Grain:** One record per first order opportunity

* dim_crm_opportunity_id

**Filters Applied to this Model:**

* Limited to first order (FO) opportunities
* Limited to FO opportunities closed in fiscal year 2026 and beyond

**Business Logic in this Model:**

* Product change engagement criteria varies by product change and is defined by Product Managers
* Product engagement flags will only be set to TRUE if a product entity associated with the opportunity interacted with that product change on or before the close date

**Callouts:**

* Not all opportunities can be mapped to a product entity. Use the `is_mapped_to_product_entity` column to determine whether or not we can map the opportunity to a product entity.
* It is possible for a product entity to appear in `map_product_entity_first_order_opportunity` and not `rpt_plg_funnel`. This will occur if the entity exists but does not meet the business logic/filtering criteria in `rpt_plg_funnel`. For example, the namespace may have been created after the first paid subscription start date, the installation might have never sent us Service Ping (only Seat Link), etc.
  * In these cases, columns like `product_deployment_type` will be populated, but `product_entity_contains_valuable_signup` and `has_team_activation` will be `Unknown`.
  * Use the `is_mapped_to_growth_metrics` column to determine whether or not a product entity associated with the opportunity is present in `rpt_plg_funnel`.
* A single opportunity may have interacted with multiple product changes prior to closing. In this case, multiple product change-related columns/flags will return TRUE.
  * Because of this, you CANNOT sum the first orders across product changes as it will lead to double-counting. (Ex. you cannot sum "first orders from product change x" and "first orders from product change y" because a product entity may have interacted with both changes)
  * This is why the impact of any specific product change on first orders should be considered _directional_.

{% enddocs %}
