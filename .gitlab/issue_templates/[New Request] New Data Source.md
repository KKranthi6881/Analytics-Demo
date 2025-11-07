<!-- This template should be used for brand new data sources. Examples: we procure a new system and need to extract the data into Snowflake, or a new object is created in an existing source (like a new object in Zuora that needs to be extracted). 

If you only need to add a new column from an existing source that is already extracted into the warehouse, please use the New Data Column template instead. -->


Please take notice of the new data source request [handbook page](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/new-data-source/#new-data-source) before submitting this new data source request. If you have any questions, please ask in the #data slack channel.
 
## Business Use Case (Please explain what this data will be used for):
 
- Select which of FY26 company objectives this new data sources will support:
   - [ ] Objective 1: Double the number of new first orders from mid-market and enterprise.
      - Context on how it supports: `  `
   - [ ] Objective 2: Accelerate Customer Value (Target: $215M Net Annual Recurring Revenue).
      - Context on how it supports: `  `
   - [ ] Objective 3: Customer Focused Innovation.
      - Context on how it supports: `  `
- Who will benefit from this data? `Team` / `Department` / `Division` / `Multiple Divisions` / `Enterprise`
- What is the time criticality? `Nice to have` / `within the next year` / `within the next 6 months` / `within next quarter` / `urgent, ASAP`
- What revenue or efficiency impact will this data have?  `< $5k` / `< $50k` / `< $500k` / `< $5M` / `> $5M`
- Is there a regulatory or legal requirement? `None/Nice to Have` / `Must Have` / `Fine and/or  Brand Damage <$1M` / `Fine and/or Brand Damage <$10M` / `Fine and/or Brand Damage > $10M-`
- Additional context or details to support the request for scheduling and prioritization: `          `
 
## Request checklist
To support the new data source triage process, try to complete the below checklist. If there is anything not sure or unknown, you can skip that point.
 
* [ ] Prefix the issue name with 'New Data Source: ', e.g. 'New Data Source: NetSuite AP data'
* [ ] Review the [current data available in the EDW](https://handbook.gitlab.com/handbook/enterprise-data/platform/#i-classfas-fa-exchange-alt-fa-fw--text-purpleiextract-and-load) and confirm it concerns a new pipeline, or a change/extension of an existing pipeline:
  - [ ] Complete new pipeline
  - [ ] Change/extension of an existing pipeline: `     `
* [ ] Do any objects in this data source need to be snapshotted? If yes, please open separate issues to have the objects snapshotted.
* [ ] Does it contain MNPI data (see the [SAFE guide](https://handbook.gitlab.com/handbook/legal/safe-framework/#sensitive) for more information about MNPI)?
* [ ] Does it contain [Personal Data](https://handbook.gitlab.com/handbook/security/data-classification-standard/#data-classification-definitions)?
* [ ] Severity in case of an incident
  - [ ] Critical - S1
  - [ ] High - S2
  - [ ] Medium - S3
  - [ ] Low - S4
* [ ] Who will be using this data, and where (dashboards, snowflake UI, etc.)?
  - `      `
* [ ] How much data needs to be loaded in the initial run? (All time, 12 months, 24 months lookback etc.) The data team adheres to [data minimization principle](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/new-data-source/#data-minimisation).
  - `      `
 
* [ ] Please list and describe any data from this source that are confidential (Classified as Red or Orange in our [Data Classification Policy](https://handbook.gitlab.com/handbook/security/data-classification-standard/#data-classification-levels))?
 - _`{data fields, columns, or objects}`_
* [ ] Please list the exact data elements from this source that would be defined as [Personal Data](https://handbook.gitlab.com/handbook/legal/privacy/#privacy-terms) and please clarify if Personal Data is required to be extracted Y/N?
 - _`{data fields, columns, or objects}`_
* [ ] Does this data have any agreed [SLO](https://handbook.gitlab.com/handbook/enterprise-data/platform/#data-sources) attached to it? If not:
   * [ ] How often does the data need to be refreshed?
 
## People matrix
| Role | Name | Gitlab Handle |
| ---- | ---- | ------------- |
| System owner | `Please provide` | `Please provide` | `Please provide` |
| Technical contact for data related questions | `Please provide` | `Please provide` |
| Technical contact for infrastructural related questions | `Please provide` | `Please provide` |
| Data access approval* | `Please provide` | `Please provide` |
| Business users who need to be informed in case of data outage | `Please provide` | `Please provide` |
 
* Data access approval will be involved in the Access Request process and need to give approval if a GitLab team member applies for raw data access.
 
## Integration Preparation
 
<!--
Sufficient access needs to be granted and verified before we can begin working on an automated extraction
--->
 
**Will there need to be access granted in order for a Data Engineer to extract this data? (example: New permissions or credentials to Salesforce in order to access the data)**
 - [ ] Yes
 - [ ] No
 - [ ] I don't know
 
**If Yes:**
- Prioritize giving access to a service account rather than any individual Data Engineer, if uncertain on which account to
use contact the Data Engineer assigned below for confirmation. 
- Where will access be required?
- Link to Access Request: <!-- This can be blank to start, will need to be added for prioritization -->
 
 
## Data Engineer tasks
 
**Triage**
* [ ] Review new source requirements and our [available solutions](https://handbook.gitlab.com/handbook/enterprise-data/platform/pipelines/#data-extraction-solutions) to select the most appropriate.
    - [ ] Ask the requester for more information if needed
* [ ] Estimate the [issue points](https://handbook.gitlab.com/handbook/enterprise-data/how-we-work/#issue-pointing), based on the current information* 
* [ ] This new data source is listed in the [tech_stack.yml](https://gitlab.com/gitlab-com/www-gitlab-com/-/blob/master/data/tech_stack.yml) and does not have `data_classification: Red`. If the data source does have `data_classification: Red`, the following approvals are required:
    - [ ] BT/Data VP-level
    - [ ] Security (Security Risk Management Officer)
    - [ ] Privacy (Lead Legal Counsel - Privacy)
    - [ ] Not applicable - this data source is already extracted and it concerns extending the current pipeline
* [ ] If it is indicated that the data source contains Personal Data and the data is intended to be extracted, work with our Legal Privacy team to obtain approval:
    - [ ] Legal Privacy (@emccrann).
* [ ] Will the Personal Data to be extracted include "sensitive Personal Data," which is data related to race/ethnicity, health or medical details, biometric or genetic data, religion, political affiliation or philosophy, sexual orientation, criminal offenses, citizenship/immigraion, or trade unions. Sensitive Personal Data may be prohibited from being processed under certain privacy legislation. If checked, the following approvals are required:
    - [ ] Legal Privacy (@emccrann)
    - [ ] People Compliance, if sensitive Personal Data is related to Team Members (@cgudgenov).
* [ ] If this requrest is related to ****Workday**, look in the [handbook](https://internal.gitlab.com/handbook/enterprise-data/platform/pipelines/#fivetranworkday---change-management) for additional steps to perform. 
 
**Admin**
 * [ ] Create issue for creation of extract process (not needed if using Stitch/FiveTran)
 * [ ] Create issue for dbt models
 * [ ] Create and link merge requests for updating relevant documentation
 
**Who should be responsible for making the data accessible and usable in the data warehouse?**
- [ ] Analyst: <!-- please tag them -->
- [ ] Analytics Engineer <!-- please tag them -->
- [ ] Data Engineer: <!-- please tag them -->

**Who can we contact in the case of external errors or source freshness problems**
- [ ] Ensure the [data source contact sheet](https://docs.google.com/spreadsheets/d/1VKvqyn7wy6HqpWS9T3MdPnE6qbfH2kGPQDFg2qPcp6U/edit#gid=0) is updated. 

<!-- Do not edit below this line -->
 
/label ~"new data source" ~"workflow::1 - triage & validation" ~"Team::Data Platform" ~"Work Category::Business Operations" 
 
 
