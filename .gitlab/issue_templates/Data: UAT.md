<!--if known, update the due date of the issue with the go live date for further updates-->

### Description

<!--short description of the project-->

### Link to the Project/General UAT related Issue

<!--link-->

### Documentation

- UAT:
- Test Cases:

### Additional Action

If needed, review the whole cohort of added charges for unified settings. Example of query:

```sql
SELECT
PRODUCT_RATE_PLAN.name,
PRODUCT_RATE_PLAN_CHARGE.name,
PRODUCT_RATE_PLAN_CHARGE.IS_SEAT_C,
* 
FROM RAW.ZUORA_CENTRAL_SANDBOX_2.PRODUCT_RATE_PLAN_CHARGE
LEFT JOIN RAW.ZUORA_CENTRAL_SANDBOX_2.PRODUCT_RATE_PLAN
ON PRODUCT_RATE_PLAN_CHARGE.PRODUCT_RATE_PLAN_ID = PRODUCT_RATE_PLAN.ID
WHERE PRODUCT_RATE_PLAN.name ILIKE '%ecosystem%' 
AND PRODUCT_RATE_PLAN_CHARGE.name NOT ILIKE '%ecosystem%' 
;
```

### Risks and Dependencies

<!--list the models that may be affected by this product being added--> 