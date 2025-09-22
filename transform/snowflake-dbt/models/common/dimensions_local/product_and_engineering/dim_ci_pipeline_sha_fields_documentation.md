# Schema update for dim_ci_pipeline SHA fields

This file documents the new SHA fields added to the dim_ci_pipeline table:

## New Fields Added:

- **sha**: The SHA hash of the commit that the pipeline was created for
- **source_sha**: The SHA hash of the source commit (used in merge request pipelines)
- **target_sha**: The SHA hash of the target commit (used in merge request pipelines)
- **before_sha**: The SHA hash of the commit before the pipeline was created

## Business Use Case:

These fields are needed to support Predictive Test Selection for the `gitlab-org/gitlab` project. The Engineering Productivity Team needs to detect test selection gaps between predictive pipelines and full pipelines by comparing whether two pipelines were running on the same commit.

## Usage:

These fields can be used to:
1. Compare commits between different pipeline runs
2. Identify which pipelines ran on the same commit
3. Support test selection gap analysis
4. Enable commit-based pipeline analysis

All SHA fields are VARCHAR type and can contain NULL values.
