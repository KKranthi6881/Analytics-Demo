{% docs finops_pipeline_desc_sandbox_projects %}

**sandbox_projects_pl**

    Mission: Map sandbox projects to specific Profit & Loss categories.
    Objective: Provide accurate allocation and reporting of sandbox project costs by pl_category.
    Granularity: N/A (mapping)
    Inputs: gcp_billing_sandbox_projects (csv seed)
    Accuracy rating: Very High
    Completeness rating: Very High

    gcp_project_id: varchar - GCP project identifier
    classification: varchar - Classification category

{% enddocs %}

{% docs finops_pipeline_desc_single_sku_pl %}

**single_sku_pl**

    Mission: Map specific SKUs or Service-SKU combinations to Profit & Loss categories.
    Objective: Enable accurate allocation and reporting of specific costs by pl_category.
    Granularity: N/A (mapping)
    Inputs: gcp_billing_single_sku_pl_mapping (csv seed)
    Accuracy rating: Very High
    Completeness rating: Very High

    service_description: varchar - Service description
    sku_description: varchar - SKU description
    type: varchar - Type of allocation
    allocation: number - Allocation value

{% enddocs %}

{% docs finops_pipeline_desc_skus_day %}

**rpt_gcp_billing_skus_day**

    Mission: Map specific SKUs or Service-SKU combinations to Profit & Loss categories.
    Objective: Enable accurate allocation and reporting of specific costs by pl_category.
    Granularity: N/A (mapping)
    Inputs: gcp_billing_single_sku_pl_mapping (csv seed)
    Accuracy rating: Very High
    Completeness rating: Very High

    service_description: varchar - Service description
    sku_description: varchar - SKU description
    type: varchar - Type of allocation
    allocation: number - Allocation value

{% enddocs %}
