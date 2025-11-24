<!-- This template should be used for adding new columns from existing data sources that are already extracted into the warehouse. Example: adding a new field from Salesforce or GitLab.com that wasn't previously included in our models. 

If you need data from a completely new system or new objects from existing systems, please use the New Data Source template instead. -->


# New Data Column Request

## Column Details

**Source System:** *Which existing data source/system contains this column? Example: SFDC, GitLab.com (the data must already be extracted into the warehouse)*

**Column Name in Source:** *Exact name of the column/field in the source system*

**Target Model(s):** *Which final data model(s) should include this column? Example: dim_user*

**Field Definition:** *Provide a clear, business-friendly definition of what this field represents. This will be used in our dbt documentation to help other users understand the data. Example: "Boolean flag indicating whether a user has admin privileges"*

## Business Context

**Priority:**  
- [ ] Urgent (business critical, needed ASAP)
- [ ] High (needed within 2 weeks)
- [ ] Medium (needed within quarter)
- [ ] Low (nice to have)

**Business Use Case:**  
*Brief explanation of what this column will be used for, how it will be consumed (dashboards, reports, etc.), and why the priority was chosen*

## Data Classification

**Does this field contain [Personal Data](https://handbook.gitlab.com/handbook/security/policies_and_standards/data-classification-standard/#orange)?** 

- [ ] Yes
- [ ] No

**Does this field contain [Customer Data](https://handbook.gitlab.com/handbook/security/policies_and_standards/data-classification-standard/#red)?** 
*Note: Snowflake is not a subprocessor so we won't be able to store customer data*

- [ ] Yes
- [ ] No

**Additional Context:**  
*If either above is Yes, provide brief description of the data sensitivity*
_______

* [ ] Legal Privacy (@emccrann) to review and approve to proceed. If sensitive personal data is involved, loop in People Compliance team.  



## Technical Details

**Data Type Expected (if available):**  
*Text, Number, Date, Boolean, etc.*

**Sample Values (if available):**  
*Example values to help with validation and understanding*

**Preferred Column Name:**  
*Do you have a preferred name for this field in the target model(s)? If blank, will use source column name*

**Transformation Logic:**  
*Any specific transformations, calculations, or business logic needed? (Optional)*

---

## For Data Team Use

- [ ] Verified source system exists in EDW
- [ ] Confirmed column exists in source tables
- [ ] Privacy/Legal review completed (if Personal/Customer Data = Yes)

<!-- Do not edit below this line -->
 
/label ~"workflow::1 - triage & validation" ~"Team::Analytics Engineering" ~"Work Category::Business Operations"