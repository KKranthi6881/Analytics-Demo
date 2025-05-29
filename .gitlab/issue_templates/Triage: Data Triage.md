# Data Triage

<!--
Please complete all items. Ask questions in the #data slack channel
--->

## Housekeeping

* [ ] Title the issue as "Week <Week Number> : Data Triage From <ISO date> To <ISO date>" where From is the first business day of the week and To is last business day of the week e.g. **Week 2 Data Triage From 2025-01-06 To 2025-01-10**.
       Week Number can be found google calendar In the Month view: Look at the left sidebar Week numbers appear in small gray text next to each week.
       If you cannot see it, go to Google Calendar - Settings, click Settings in the drop down, search View Options and check the "Show week numbers" checkbox.
**Note:** One triage issue is opened per week, clearly stating the date range it is valid for; however, triaging tasks should still be done daily.
* [ ] Assign this issue to the Analytics Engineer and Data Engineer that is on triage (you can find this information by checking the Triage calendar, part of the Data Program calendar)
* [ ] [Add a weight to the issue](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#issue-pointing)
* [ ] Link any issues opened as a result of Data Triage to this `parent` issue.
* [ ] Link the previous week triage issue to present week's triage issue.

<details><summary>Analytics Engineer tasks</summary>
The focus area for the Analytics Engineer are the `DBT` models including the applied tests. The source for the tasks below are the Airflow logs posted in **#analytics-pipelines** .

* [ ] Review each slack message in the **#data-triage** channel, which will inform the triager of what issues have been opened in the data team project that week.  Because this channel can sometimes be difficult to keep track of, you **should** also look at [issues with the ~"Needs Triage" label](https://gitlab.com/gitlab-data/analytics/-/issues?label_name%5B%5D=Needs+Triage&scope=all&state=opened), as this label is added every hour to issues that may have been missed.
    - [ ] For each issue opened by a non-Data Team member, label the issue by:
        - [ ] Adding the `Workflow::start (triage)` and `Triage` label
        - [ ] Adding additional [labels](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#issue-labeling)
        - [ ] Assigning the issue based on:
            - [ ] the [CODEOWNERS file](https://gitlab.com/gitlab-data/analytics/blob/master/CODEOWNERS) for specific dbt model failures
            - [ ] the [functional DRIs](https://about.gitlab.com/handbook/business-ops/data-team/organization/#team-organization)
            - [ ] OR to the  Manager, Data if you aren't sure.

* [ ] [Create an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20AE) for each new failed DBT model.
    * [ ] Link to all resulting issues and MRs in slack in **#analytics-pipelines**.
    * [ ] Use the AE issue template to resolve the dbt-run failure.
* [ ] [Create an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20AE) for each new failed DBT test.
    * [ ] Link to all resulting issues and MRs in slack in **#analytics-pipelines**
    * [ ] Use the AE issue template to resolve the dbt-test failure.
* [ ] Review all dbt-test warnings and [create an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20AE) if needed
* [ ] Investigate and respond to each **active** failure and alert in **#analytics-pipelines** by:
    * [ ] Updating the [Monte Carlo](https://getmontecarlo.com/monitors) status via Slack according to the defined action
    * [ ] [Creating an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20AE) for each failure or relevant alert or reference the failure or alert in a related DBT Model Run failure issue. Use the AE issue template to resolve the Monte Carlo failure and alert.
    * [ ] [Opening an incident issue](https://gitlab.com/gitlab-data/analytics/-/issues/new?issuable_template=%5BReport%5D%20Incident%20Template&issue[issue_type]=incident) when the failure requires [immediate action](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#incidents) in order to avoid or rememdy a data outage.
        * [ ] Link to all resulting incidents/issues and MRs in Slack

*Occasionally you we encounter connection errors, in which case [re-running the Airflow task](https://airflow.apache.org/docs/apache-airflow/1.10.15/dag-run.html#re-run-tasks) may be more appropriate than creating an issue. If the connection error persists then create an issue and escalate to the triage Data Engineer.*

* [ ] At the end of your triage day post EOD message to slack along with a link to this issue in **#analytics-pipelines** and **#data-triage** so that it is clear for the next triager what time to check for issues from.

### Prepare for Next Milestone

* [ ] Refine Issues for Next Milestone: for issues that have missing or poor requirements, add comments in the issue asking questions to the Business DRI.
* [ ] Update the planning issues for this milestone and the next milestone
* [ ] Close/clean-up any irrelevant issues in your backlog.

<details>
<summary>instructions</summary>

```
dbt-test errors: <Link to airflow log>

Completed with x errors and x warnings:

##### Existing errors
| Issue | Error |
| ----- | ----- |

##### New errors
| Issue | Error |
| ----- | ----- |

##### Warnings
| Warning |
| ------- |
```

* Quick procedure to cleanup the log:
  1. Open any text editor with a regex find and replace; run through the below strings doing a find and replace for all:
        * `^(?!.*(Failure in test|Database error|Warning)).*$`
        * `^\[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2},\d{3}\] INFO - b'\\x1b\[0m`
        * `\\n'`
        * `^\R`
  2. In order, each of these lines:
     1. Removes all lines without Database Failure or Test Failure
     2. Removes date and INFO from each line
     3. Removes extra characters from the end of the string
     4. Removes empty lines

</details>
</details>


<details><summary>Data Engineer tasks</summary>
The focus area for the Data Engineer are the Data Pipelines and Data Infrastructure.

<table>
<tr>
<th colspan="2">Task</th>
<th>Monday</th>
<th>Tuesday</th>
<th>Wednesday</th>
<th>Thursday</th>
<th>Friday</th>
</tr>
<tr>
<td rowspan="5">

Investigate and respond to each **active** failure and alert in **#data-pipelines** and **#data-prom-alerts** by:
</td>
<td>

Updating the [Monte Carlo](https://getmontecarlo.com/monitors) status via Slack according to the defined action
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
<tr>
<td>

[Creating an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20DE) for each failure or relevant alert.
</td>
<td>

* [ ] Done
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
<tr>
<td>

[Opening an incident issue](https://gitlab.com/gitlab-data/analytics/-/issues/new?issuable_template=%5BReport%5D%20Incident%20Template&issue%5Bissue_type%5D=incident) when the failure requires [immediate action](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#incidents) in order to avoid or remedy a data outage.

* Notify Data Customers of any [data refresh SLO](https://handbook.gitlab.com/handbook/enterprise-data/platform/#extract-and-load) breach by posting a message to the `#data` Slack channel using the appropriate Data Notification Template.
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
<tr>
<td>

Investigate the `Data Warehouse::Impact Check` [MR list](https://gitlab.com/groups/gitlab-org/-/merge_requests?scope=all&state=all&label_name%5B%5D=Data%20Warehouse%3A%3AImpact%20Check&draft=no&approved_by_usernames%5B%5D=Any) for any schema changes to the gitlab/customers database. More detail in the [handbook](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/triage/#gitlabcom-databases-structure-changes).
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
<tr>
<td>

Check for any unresolved [alerts](https://getmontecarlo.com/alerts?statuses=no_status&is_normalized=false) (incidents with `No Status`) in Monte Carlo. **All such incidents should be given the appropriate status and have an open issue on the **[**DE - Triage Errors board**](https://gitlab.com/groups/gitlab-data/-/boards/1917859) end of day.
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
<tr>
<td colspan="2">

At the end of your working day post EOD message to slack along with a link to this issue only in **#data-pipelines** so that it is clear demarcation that all the alert until this point has either open issue in [DE - Triage Errors board](https://gitlab.com/groups/gitlab-data/-/boards/1917859) or issue has been resolved.
</td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
<td>

* [ ] Done </td>
</tr>
</table>

In addition to these tasks, the Data Engineer on triage should be focused on resolving these issues, including the backlog found on the [DE - Triage Errors board](https://gitlab.com/groups/gitlab-data/-/boards/1917859) as well as updating the [runbooks](https://gitlab.com/gitlab-data/runbooks) project where relevant.

### Data Notification Templates

Use these to notify stakeholders of Data Delays.

<details>
<summary><i>Data Source Delay Templates</i></summary>

Post notices to #data and cross-post to #whats-happening-at-gitlab

#### GitLab.com

Follow the [runbook](https://gitlab.com/gitlab-data/runbooks/-/blob/main/Gitlab_dotcom/Gitlab_DB_recreation_failure.md) for the communication around GitLab.com data incidents.

#### Salesforce

Message: We have identified a delay in the `Salesforce` data refresh and this problem potentially impacts any Sales related KPIs or SiSense dashboards. We are actively working on a resolution and will provide an update once the KPIs and SiSense dashboards have been brought up-to-date.

The `Salesforce` data in the warehouse and downstream models is accurate as of YYYY-MM-DD HH:MM UTC (HH:MM PST).

The DRI for this incident is `@username`.

The link to the Data Team Incident issue is <link>

`CC @jakebielecki, @leework, @Jack, @mvilain, @gtmanalyticstriage, @product-analysts @datateam`

#### Zuora

Message: We have identified a delay in the `Zuora` data refresh and this problem potentially impacts any Financial KPIs or SiSense dashboards. We are actively working on a resolution and will provide an update once the KPIs and SiSense dashboards have been brought up-to-date.

The `Zuora` data in the warehouse and downstream models is accurate as of YYYY-MM-DD HH:MM UTC (HH:MM PST).

The DRI for this incident is `@username`.

The link to the Data Team Incident issue is <link>

`CC @jakebielecki, @leework, @Jack, @mvilain, @gtmanalyticstriage, @product-analysts @datateam`

#### General

We have identified a delay in the `DATA SOURCE` data refresh. We are actively working on a resolution and will provide an update once data has been brought up-to-date.

The `DATA SOURCE` data in the warehouse and downstream models is accurate as of YYYY-MM-DD HH:MM UTC (HH:MM PST).

The DRI for this incident is `@username`.

The link to the Data Team Incident issue is <link>

</details>
</details>

<details><summary>Data Platform Triager tasks</summary>
The focus area for the Data Platform Triager are the Data Platform issues and infrastructure.

* [ ] Investigate and respond to each **active** failure and alert in **#data-pipelines** and **#data-prom-alerts** by:
    * [ ] Updating the [Monte Carlo](https://getmontecarlo.com/monitors) status via Slack according to the defined action
    * [ ] [Creating an issue](https://gitlab.com/gitlab-data/analytics/issues/new?issuable_template=Triage%3A%20Errors%20DE) for each failure or relevant alert.
    * [ ] [Opening an incident issue](https://gitlab.com/gitlab-data/analytics/-/issues/new?issuable_template=%5BReport%5D%20Incident%20Template&issue%5Bissue_type%5D=incident) when the failure requires [immediate action](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#incidents) in order to avoid or remedy a data outage.
        * [ ] Notify Data Customers of any [data refresh SLO](https://handbook.gitlab.com/handbook/enterprise-data/platform/#extract-and-load) breach by posting a message to the `#data` Slack channel using the appropriate Data Notification Template.

* [ ] Check for any unresolved [alerts](https://getmontecarlo.com/alerts?statuses=no_status&is_normalized=false) (incidents with `No Status`) in Monte Carlo. **All such incidents should be given the appropriate status and have an open issue on the **[**Data Platform - Triage Errors board**](https://gitlab.com/groups/gitlab-data/-/boards/1917859) end of day.

* [ ] Process new issues as follows:
    * [ ] Review all new issues with no assignee and the workflow label `triage` from [this issue list](https://gitlab.com/groups/gitlab-data/-/issues/?sort=updated_desc&state=opened&assignee_id=None&label_name%5B%5D=Team%3A%3AData%20Platform&label_name%5B%5D=workflow%3A%3A1%20-%20triage&first_page_size=100)
    * [ ] Assign all issues to yourself as the triager
    * [ ] For each issue:
        * [ ] Triage, validate, and refine the issue - following the defined [workflow criteria](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#workflow-summary)
        * [ ] If you cannot prepare it adequately:
            * [ ] Assign to a team member with domain expertise, OR
            * [ ] Assign to Director Data Platform if appropriate expertise is unknown
        * [ ] If an issue is **1-2** [issue points](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#issue-pointing), fully implement the solution (move through all workflow stages up to `workflow::6 - review`)
        * [ ] If an issue is **3 or more** issue points, label as `workflow::4 - ready to develop`:
            * [ ] If not urgent: Unassign yourself and place the issue in the backlog
            * [ ] If urgent: Align with a team member on assignment or assign to Director Data Platform

* [ ] Work on open issues on the [Data Platform - Triage Errors board](https://gitlab.com/groups/gitlab-data/-/boards/1917859):
    * [ ] If an open incident or issue is already assigned, ensure progress is being made
    * [ ] If there is no work to be performed on incidents or issues on the board, work on your regular work assignments

* [ ] At the end of your working day post EOD message to slack along with a link to this issue in **#data-pipelines** so that it is clear demarcation that all the alerts until this point have either open issues in [Data Platform - Triage Errors board](https://gitlab.com/groups/gitlab-data/-/boards/1917859) or issues have been resolved.

### New Issue Triaging Workflow

```mermaid
flowchart TD
    A[New Issue] --> B[Assign issue to themself]
    B --> C[workflow::1 - triage]
    C --> D[workflow::2 - validation]
    D --> E[workflow::3 - refinement]
    F[Assign to other Team Member or Data Platform Team Lead ]
    C -->|If unable to perform| F
    D -->|If unable to perform| F
    E -->|If unable to perform| F
    E -->G{Can complete}
    G -->|No and urgent| F
    G -->|No not urgent| H[workflow::4 - ready to develop]
    G -->|Yes| J[workflow::5 - development]
    J -->K[workflow::6 - review]
    U[Unassign]
    F-->U
    H-->U
    K-->U
```
</details>

## Sensitive Data Nullified Columns

Several columns were nullified or removed entirely from Snowflake, due to work being done to remove all red / sensitive data from Snowflake.
You can find details on those columns in the [Sensitive Data Handbook entry](https://internal.gitlab.com/handbook/enterprise-data/platform/sensitive-data/) and use it as a quick check, whenever some clarification request comes over via Slack, where team members are wondering why some data is suddenly missing.


/label ~"workflow::5 - development" ~"Housekeeping" ~"Data Team" ~"Documentation" ~"Triage" ~"Priority::1-Ops"

/assign me
