# Add internal namespaces/projects request

## Requestor Prerequisites Checklist [REQUIRED]

Please ensure the following are followed:

- [ ] I have read and understood the [Internal Only Filtering handbook page](https://internal.gitlab.com/handbook/enterprise-data/platform/pipelines/#internal-only-filtering).
- [ ] Namespace(s)/project(s) are added to the appropriate seed file:
  - For projects: [internal_gitlab_projects.csv](https://gitlab.com/gitlab-data/analytics/-/blob/master/transform/snowflake-dbt/seeds/seed_data/internal_gitlab_projects.csv)
  - For namespaces: [internal_gitlab_namespaces.csv](https://gitlab.com/gitlab-data/analytics/-/blob/master/transform/snowflake-dbt/seeds/seed_data/internal_gitlab_namespaces.csv)

Next, continue to the backfill checklist below.

## Requester Backfill Checklist [REQUIRED]

Complete all applicable items below. Refer to the detailed sections that follow for more information.

- [ ] I understand that backfilling is resource-intensive and requires Data Engineering involvement
- [ ] **Choose one:**
  - [ ] I do NOT need backfilled data (historical data), please write the following:
	```md
	/assign_reviewer @<codeowner> 
	 Hi @<CODEOWNER>, can you please review/merge the seed file.
	 A backfill is NOT needed.
	``` 
  - [ ] I DO need backfilled data (historical data) - complete the items below:
    - [ ] I have provided timeline expectations and business justification below
    - [ ] Large tables (`ci_builds`, `ci_pipelines`):
      - [ ] My request does NOT involve these tables
      - [ ] My request involves these tables and I've provided justification below
    - [ ] dbt refresh timing:
      - [ ] I can wait until the first Sunday of the month
      - [ ] I need dbt models refreshed ASAP, and I've provided justification below
    - [ ] Assign Data Engineering Team member who is on triage for backfill execution (see below steps to check which member is on triage). Please write something like:
	```md
	/assign_reviewer @<de_member_on_triage> (see handover instructions to find the team member on triage)
	 Hi @<de_member_on_triage>, can you please do the following:
	 - review/merge the seed file
	 - run the backfill process as mentioned in the Data Platform Team Tasks section
	````

---

## Backfill - Detailed information

### About Backfill Process

After merging this MR, newly added namespaces and/or groups are extracted from that moment in time onwards (no retro/backfill). If historical data is needed, we have to perform a backfill of the data.

### Timeline & Business Justification

**Timeline expectations:**
<!-- Please specify when you need the backfilled data and any deadlines -->

**Business justification:**
<!-- Please explain why historical data is needed and the business impact -->

### Large Table Considerations

The following tables are not backfilled by default due to their size unless there is strong business justification:

* ~~ci_builds~~
* ~~ci_pipelines~~

**Additional justification for large tables:**
<!-- If your request involves the above tables, please provide detailed justification -->

### dbt Model Refresh

dbt models need to be full_refreshed, which is a costly process. We have a scheduled monthly full_refresh on the **first Sunday** of each month.

**Justification for immediate dbt refresh:**
<!-- If you need dbt models refreshed ASAP, please provide justification for why it can't wait until the scheduled monthly refresh -->

### Handover Instructions

You can find the Data Engineering team member on triage by referring to the Data Team triage calendar, or tagging in slack `@dataplatformtriage`

## Reviewer [Data Platform Team] Checklist

<!-- To be completed by @gitlab-data/engineers -->

- [ ] Review requester backfill checklist above
- [ ] Review changes to the seed file, if approved proceed with merge
- [ ] If backfill is needed, refer to [Runbook instructions](https://gitlab.com/gitlab-data/runbooks/-/blob/main/Gitlab_dotcom/internal_table_refresh/internal_namespace_and_projects.md)
	- [ ] pgp backfill
	- [ ] dbt full_refresh if requested/justified
- [ ] Update issue with completion status and any limitations

/label ~"internal_only" ~"Team::Data Platform" ~"workflow::1 - triage & validation"