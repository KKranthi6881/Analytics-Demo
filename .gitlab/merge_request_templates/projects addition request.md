# Add internal namespaces/projects request

## Requestor Prerequisites Checklist

Please ensure the following are followed:

- [ ] I have read and understood the [Internal Only Filtering handbook page](https://internal.gitlab.com/handbook/enterprise-data/platform/pipelines/#internal-only-filtering).
- [ ] Namespace(s)/project(s) are added to the appropriate seed file:
  - For projects: [internal_gitlab_projects.csv](https://gitlab.com/gitlab-data/analytics/-/blob/master/transform/snowflake-dbt/data/internal_gitlab_projects.csv)
  - For namespaces: [internal_gitlab_namespaces.csv](https://gitlab.com/gitlab-data/analytics/-/blob/master/transform/snowflake-dbt/data/internal_gitlab_namespaces.csv)
- [ ] dbt models need to be full_refreshed, which is a costly process. Can you wait until the **first Sunday** of the month for the scheduled dbt monthly full_refresh to be run?
    - [ ] Yes
    - [ ] No
- [ ] Handover to a Data Platform Team Member

### Backfill

After merging this MR, newly added namespaces and or groups are extracted from that moment in time onwards (no retro/backfill). If historical data is needed, we have to perform a backfill of the data.

- [ ] I understand that backfilling is resource-intensive

**Timeline expectations:**
<!-- Provide context about which timelines are targeted. **Note:** Part of the data loading process is fully refreshed every first Sunday of the month. We prefer to wait for this process to save on additional resource costs. -->

**Business justification:**  
<!-- Provide a detailed explanation of why this backfill is needed and the expected business impact -->

### Tables/data areas that require backfill

- [ ] epics
- [ ] issues
- [ ] labels
- [ ] merge_requests
- [ ] namespaces
- [ ] projects
- [ ] routes
- [ ] milestones

#### These tables we will not backfill because of size
- ~~notes~~
- ~~ci_builds~~
- ~~ci_pipelines~~

## Data Platform Team Tasks

<!-- To be completed by @gitlab-data/engineers -->

- [ ] Review seed file changes and approve MR
- [ ] Assess backfill feasibility and impact
- [ ] Execute backfill process following the [internal tables backfill runbook](https://gitlab.com/gitlab-data/runbooks/-/blob/main/Gitlab_dotcom/backfill_internal_tables.md)
- [ ] Validate data integrity after backfill by checking the newly added project/namespace is listed in the raw Snowflake table
- [ ] Update issue with completion status and any limitations
- [ ] Handover this request to an Analytics Engineer if a dbt backfill is required (cannot wait for the first Sunday of the month) 

## Analytics Engineering Tasks

- [ ] Perform a full refresh on the relevant dedupe+ source tables. [dbt full_refresh instructions](https://gitlab.com/gitlab-data/runbooks/-/blob/main/Gitlab_dotcom/backfill_internal_tables.md#backfilling-dbt-downstream-models)
- [ ] Ensure data is flowing correctly into the final source tables.
- [ ] Validate data consistency and integrity.

/label ~"internal_only" ~"Platform" ~"workflow::1 - triage" ~"Triage::Platform"
