# Data Quality Issue

## Data Quality Reporter Section to Complete

Instructions:

The Data Quality Problem reporter should review all questions in the below section of the issue template and provide responses for all applicable questions. This will help the Team to validate the Data Quality problem and determine what is the right approach to resolve the problem.

**Requirements**
- For P0/P1 issues: Notify #data-team Slack channel immediately
- Include evidence: SQL queries, screenshots, specific examples
- Check for existing similar issues before creating new one

## Issue Classification & Priority
**Priority Level:** 
- [ ] P0 - Critical (4hr response) - Revenue/customer affecting
- [ ] P1 - High (24hr response) - Executive reporting/strategy affected  
- [ ] P2 - Medium (72hr response) - Operational inefficiency
- [ ] P3 - Low (1 week response) - Minor inconvenience

**Prevention Score:** 
- [ ] 1 - Not Preventable (External factors, vendor issues)
- [ ] 2 - Difficult to Prevent (Complex dependencies, multiple systems)
- [ ] 3 - Moderately Preventable (Requires significant process changes)
- [ ] 4 - Easily Preventable (Simple validation or monitoring would catch)
- [ ] 5 - Highly Preventable (Basic checks or existing processes should have caught)

**Data Quality Dimension:**
- [ ] Accuracy - Incorrect values vs reality
- [ ] Completeness - Missing required data
- [ ] Consistency - Conflicting data across systems
- [ ] Timeliness - Outdated or delayed data
- [ ] Validity - Format/constraint violations
- [ ] Uniqueness - Duplicate records

## Problem Description

### What is the problem?
<!-- Provide detailed description of the data quality issue -->


### Where did you discover this data quality problem?
<!-- Specify dashboard, report, system, or process where issue was found -->


### When did you first discover this data quality problem?
<!-- Date and time of discovery -->


## Impact Assessment

### Business Impact
**Customer Impact:** <!-- Number of customers affected or "None" -->

**ARR Impact:** <!-- Dollar amount or "None" -->

**Records Impacted:** <!-- Number of records affected -->

**Strategic Impact:**
- [ ] Product roadmap decisions affected
- [ ] Pricing research impacted
- [ ] Customer value realization insights missing
- [ ] Feature adoption analysis limited
- [ ] Other: <!-- Specify -->

### Affected Data Domain
- [ ] Sales (pipeline, customer retention metrics)
- [ ] Finance (billing, revenue, subscriptions)
- [ ] Product (usage, feature adoption, instrumentation)
- [ ] Marketing (campaigns, attribution)
- [ ] People (employee data, organizational metrics)

## Root Cause Analysis

### Root Cause Category
- [ ] Source System Issues - Data entry problems, instrumentation issues
- [ ] Integration Issues - ETL/pipeline failures, sync errors
- [ ] Business Rule Issues - Logic errors, calculation mistakes
- [ ] Process Issues - Manual validation failures, workflow gaps
- [ ] Infrastructure Issues - System performance, reliability
- [ ] Training Issues - User error patterns, misinterpretation

### Technical Details
<!-- Provide technical root cause explanation, SQL queries, code snippets, Screenshots of incorrect data, Specific Record examples, Error messages or logs, Before/after comparisons if applicable -->
```sql
-- Include relevant SQL or code here
```

### Correct Values/Expected Behavior
<!-- If possible, provide what the correct values/numbers should be -->


## Systems & Data Sources

### Primary Affected System
- [ ] Salesforce/SFDC
- [ ] Snowflake
- [ ] Tableau
- [ ] Gainsight
- [ ] Zuora
- [ ] CustomersDot
- [ ] GitLab.com
- [ ] Snowplow
- [ ] Monte Carlo
- [ ] Other: <!-- Specify -->

### Source Systems Creating This Data
<!-- Check all that apply -->
- [ ] Versions App
- [ ] Salesforce
- [ ] Zuora
- [ ] CustomersDot
- [ ] GitLab.com
- [ ] LicenseDot
- [ ] Snowplow
- [ ] Google Analytics
- [ ] Marketo
- [ ] Other: <!-- Specify -->

### Identifying Fields
<!-- UUID/Hostname, Namespace_ID, Subscription ID, etc. -->


### Product Delivery Types Impacted
- [ ] SaaS
- [ ] Self-Managed
- [ ] Both
- [ ] None

## Team Ownership & RACI

### Responsible Team (Who will fix this?)
- [ ] Analytics Engineering
- [ ] Analytics Instrumentation
- [ ] Product Data Insights
- [ ] Data Platform
- [ ] Customer Success Team
- [ ] Product Fulfillment Team
- [ ] Engineering Team
- [ ] Sales Systems
- [ ] Zuora Billing Team
- [ ] Marketing Team
- [ ] People Team
- [ ] Other : <!-- Specify -->
- [ ] Not Sure

### Accountable (Who owns the outcome?)
<!-- Usually Data team or Domain Owner -->


### Consulted (Who needs to provide input?)
<!-- List teams/individuals -->


### Informed (Who needs updates?)
<!-- List stakeholders -->


## Resolution & Prevention

### Immediate Fix Required
<!-- 
Describe SPECIFIC actions needed:
- Exact queries/code to run
- Systems to update
- Data to correct
- Temporary workarounds if applicable
Be detailed enough that another team member could execute the fix
-->


### Validation Steps
- [ ] DBT tests added/updated
- [ ] Monte Carlo monitors configured
- [ ] Cross-system validation completed
- [ ] Historical data impact assessed
- [ ] Documentation updated

### Prevention Measures
- [ ] Engineering validation checklist updated
- [ ] CI/CD pipeline validation added
- [ ] Cross-team notification process established
- [ ] Automated monitoring implemented
- [ ] Process documentation created

## Related Issues & Context

### Related to Existing DQ Issues?
<!-- Link to related issues from Product Usage Data Quality Issues Epic or other epics -->
- Related issues: #

### Similar Patterns
<!-- Have we seen this type of issue before? Link to similar resolved issues -->


### External Team Issue Created?
- [ ] Yes - Issue #: 
- [ ] No
- [ ] Not needed - Data Team owns resolution

## Escalation Status

### Requires Escalation?
- [ ] No escalation needed
- [ ] Level 2 - Manager (cross-team coordination)
- [ ] Level 3 - Director (customer impact)
- [ ] Level 4 - Executive (revenue >$1M, systemic failures)

### Customer Communication Required?
- [ ] Yes <!-- (For example: CSMs notified via slack etc.) -->
- [ ] No

---

## Checklist Before Closing

### Resolution Checklist
- [ ] Root cause identified and documented
- [ ] Fix implemented and tested
- [ ] Downstream impacts assessed
- [ ] Monitors/alerts configured
- [ ] Documentation updated
- [ ] Stakeholders notified
- [ ] Prevention measures implemented

### Data Quality Program Tracking
- [ ] Issue added to FY26 Q[X] DQ tracking
- [ ] Prevention score assessed
- [ ] Pattern documented for future prevention
- [ ] Team capability gaps identified

---

## ⚠️ FINAL CHECKLIST BEFORE SUBMISSION
<!-- Ensure these are complete or the issue will be returned -->
- [ ] All required sections filled with specific details
- [ ] Priority level matches the defined criteria
- [ ] Evidence included (queries, screenshots, data samples)
- [ ] One option selected from each checkbox group
- [ ] Labels command prepared at bottom
- [ ] Slack notification sent for P0/P1 issues
- [ ] Related issues searched and linked
- [ ] RACI assignments clear and complete

---

**Required Labels - Select One from Each Category:**

1. **Core Label** (always apply):
   - `Data Quality Issue`

2. **Priority** (select one):
   - `DQ-Priority-P0` / `DQ-Priority-P1` / `DQ-Priority-P2` / `DQ-Priority-P3`

3. **Domain** (select one):
   - `Domain: Sales` / `Domain: Finance` / `Domain: Product` / `Domain: Marketing` / `Domain: People`

4. **Responsible Team** (select one):
   - `Team: Analytics Engineering`
   - `Team: Analytics Instrumentation`
   - `Team: Product Data Insights`
   - `Team: Data Platform`
   - `Team: Customer Success`
   - `Team: Product Fulfillment`
   - `Team: Engineering`
   - `Team: Sales Systems`
   - `Team: Zuora Billing`
   - `Team: Data Governance`
   - `Team: Other`
   - `Team: Not Sure`

5. **Prevention Score** (select one):
   - `Prevention-Score-1` through `Prevention-Score-5`

6. **DQ Dimension** (select one):
   - `DQ-Accuracy` / `DQ-Completeness` / `DQ-Consistency` / `DQ-Timeliness` / `DQ-Validity` / `DQ-Uniqueness`

7. **Root Cause** (select one):
   - `RC-Source-System` / `RC-Integration` / `RC-Business-Rules` / `RC-Process` / `RC-Infrastructure` / `RC-Training`

### Quick Label Command Template:
```
/label ~"Data Quality Issue" ~"DQ-Priority-XX" ~"Domain: XX" ~"Team: XX" ~"Prevention-Score-X" ~"DQ-XX" ~"RC-XX" ~"workflow::1 - triage & validation"
```

### Example for P0 Product Issue owned by Analytics Engineering:
```
/label ~"Data Quality Issue" ~"DQ-Priority-P0" ~"Domain: Product" ~"Team: Analytics Engineering" ~"Prevention-Score-4" ~"DQ-Accuracy" ~"RC-Integration" ~"workflow::1 - triage & validation"
```