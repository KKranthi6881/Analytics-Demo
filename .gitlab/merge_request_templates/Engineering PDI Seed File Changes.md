<!---
  Use this template when making changes to Engineering/PDI seed files.
  These changes often require backfilling in the data pipeline and coordination between teams.
--->

## Issue
<!---
Link the Issue this MR closes
--->
Closes #

## Solution

Describe the changes being made to the Engineering/PDI seed files and why they are needed.

### Affected Seed Files

Please check all seed files that are being modified in this MR:

- [ ] `transform/snowflake-dbt/seeds/seed_engineering/projects_part_of_product.csv`
- [ ] `transform/snowflake-dbt/seeds/seed_data/internal_gitlab_installations.csv`
- [ ] `transform/snowflake-dbt/seeds/seed_data/internal_gitlab_namespaces.csv`
- [ ] Other Engineering/PDI seed files (please specify): _____________

### Data Pipeline Impact

- [ ] Changes may require backfilling in the GitLab.com PostgreSQL pipeline
- [ ] Downstream dbt model refreshes may be needed
- [ ] No downstream impact expected

### Team Coordination

**Required Reviews and Coordination:**
- [ ] Data Platform team review (@gitlab-data/engineers) - Required for seed file approval and pipeline backfilling coordination
- [ ] Analytics Engineering team coordination (@gitlab-data/analytics-engineers) - Required for downstream dbt model refreshes

### Related Links

Please include links to any related MRs and/or issues.

**Runbook Reference:** https://gitlab.com/gitlab-data/runbooks/-/blob/main/Gitlab_dotcom/backfill_internal_tables.md

## All MRs Checklist
* [ ] [Label hygiene](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#issue-labeling) on issue
* [ ] Pipelines pass
* [ ] Branch set to delete
* [ ] Commits NOT set to squash
* [ ] This MR is ready for final review and merge
* [ ] Resolve all threads
* [ ] Remove the `Draft:` prefix in the MR title before assigning to reviewer
* [ ] Assigned to Data Platform team reviewer for seed file approval

### Which pipeline job do I run?
See our [handbook page](https://handbook.gitlab.com/handbook/enterprise-data/platform/ci-jobs/) on our CI jobs to better understand which job to run.

## Data Platform Team Review Checklist
* [ ] Seed file changes reviewed and approved
* [ ] Backfilling requirements assessed
* [ ] Coordination with Analytics Engineering team initiated if downstream impact exists
* [ ] Check before setting to merge

## Analytics Engineering Team Coordination
* [ ] Downstream dbt model impact assessed
* [ ] Required model refreshes identified and planned
* [ ] Coordination with Data Platform team completed

## Further changes requested
* [ ] AUTHOR: Uncheck all boxes before taking further action.