# Gong Data Migration - Workspace Models

This directory contains workspace models that recreate the enriched Gong data using Gong Cloud sources from Snowflake, replacing the original Gong API-based models.

## Overview

The original Gong data models retrieved already enriched data from the Gong API, while the new Gong Cloud models retrieve raw data from a Snowflake database. These workspace models join together the Gong Cloud source models to recreate the enriched datasets.

## Migration Mapping

| Original Gong Model | New Workspace Model | Description |
|-------------------|-------------------|-------------|
| `gong_call_source` | `wk_gong_calls_enriched` | Enriched call data with participants, recordings, and interaction stats |
| `gong_call_tracker_source` | `wk_gong_call_trackers_enriched` | Call tracker instances with tracker definitions |
| `gong_tracker_source` | `wk_gong_trackers_enriched` | Tracker definitions with usage statistics |
| `gong_users_source` | `wk_gong_users_enriched` | User data with activity stats and CRM mappings |
| `gong_transcript_source` | `wk_gong_transcripts_enriched` | Parsed transcript sentences with speaker info |
| `gong_call_interaction_source` | `wk_gong_call_interactions_enriched` | Interaction data from stats and comments |
| `gong_call_topic_source` | `wk_gong_call_topics_enriched` | Topics extracted from call spotlight |
| `gong_call_context_integration_source` | `wk_gong_call_context_integrations_enriched` | CRM integration context |
| `gong_call_content_action_item_source` | `wk_gong_call_content_action_items_enriched` | Action items from next steps and comments |

## Key Joins and Relationships

### Core Relationships
- **Conversations**: The `conversation_key` is the primary joining field across most Gong Cloud tables
- **Calls**: `gong_cloud_calls_source` provides the main call information
- **Users**: `gong_cloud_users_source` provides user details, enhanced with activity from `gong_cloud_gong_usage_source`
- **Participants**: `gong_cloud_conversation_participants_source` links users to conversations

### Data Enrichment Sources
1. **Call Recordings** (`gong_cloud_call_recordings_source`) - Media information, duration, language
2. **Interaction Stats** (`gong_cloud_interaction_stats_source`) - Talk ratios, question rates, interactivity scores
3. **Conversation Trackers** (`gong_cloud_conversation_trackers_source`) - Tracker usage per conversation
4. **Comments** (`gong_cloud_comments_source`) - User comments and potential action items
5. **Meetings** (`gong_cloud_meetings_source`) - Meeting metadata and organization details
6. **Transcripts** (`gong_cloud_call_transcripts_source`) - Raw transcript JSON data

## Implementation Notes

### Data Structure Assumptions
- **Transcript JSON**: The transcript parsing assumes a specific JSON structure with a `sentences` array. This may need adjustment based on actual data format.
- **Call Spotlight**: Action items and topics are extracted from `call_spotlight` JSON, which may have varying structures.
- **Speaker Mapping**: Speaker IDs from transcripts are mapped to participants, but this relationship may need refinement.

### Business Logic Placeholders
Several fields from the original Gong models are not directly available in Gong Cloud and use placeholder logic:
- **Timing Information**: Start times for trackers and interactions use placeholders
- **Phone Numbers**: Not available in Gong Cloud users table
- **Creation Dates**: Some creation timestamps use current timestamp as placeholder

### Data Quality Considerations
- **Deleted Records**: All models filter out records where `is_deleted = TRUE`
- **NULL Handling**: Extensive use of `COALESCE` and `LEFT JOIN` to handle missing data
- **Deduplication**: Some joins may create multiple rows that need business logic for deduplication

## Usage Instructions

1. **Deploy Models**: Run `dbt run --models +wk_gong_*_enriched` to build all enriched models
2. **Test Data Quality**: Run `dbt test --models +wk_gong_*_enriched` to validate data integrity
3. **Update Downstream**: Modify downstream models to reference these new workspace models instead of the original Gong sources
4. **Validate Results**: Compare row counts and key metrics between old and new models during transition period

## Customization Required

Before production use, review and customize:

1. **JSON Parsing**: Adjust transcript and call spotlight JSON parsing based on actual data structure
2. **Business Rules**: Implement specific business logic for field mappings and categorizations
3. **Performance**: Add appropriate indexes and partitioning for large datasets
4. **Data Validation**: Add specific data quality tests based on business requirements

## Migration Timeline

1. **Phase 1**: Deploy workspace models alongside existing Gong models
2. **Phase 2**: Update downstream dependencies to use workspace models
3. **Phase 3**: Validate data consistency and business logic
4. **Phase 4**: Deprecate original Gong API models
5. **Phase 5**: Remove original models after validation period