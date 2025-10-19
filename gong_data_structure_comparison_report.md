# Gong Cloud vs Gong Source Models: Data Structure Comparison Report

## Executive Summary

This report analyzes the differences between the original Gong API-based source models and the new Gong Cloud source models in the GitLab Data Team analytics project. The migration represents a shift from enriched API data to raw Snowflake database data, requiring significant data transformation and enrichment logic.

## Overview of Data Sources

### Original Gong Source Models
- **Database**: RAW
- **Schema**: gong
- **Loader**: Fivetran
- **Data Source**: Gong API (enriched data)
- **Total Tables**: 10 tables

### New Gong Cloud Source Models  
- **Database**: GONG
- **Schema**: gong_data_cloud
- **Loader**: Fivetran
- **Data Source**: Gong Data Cloud (raw Snowflake data)
- **Total Tables**: 21 tables

## Detailed Data Structure Comparison

### 1. Call Data Structure

#### Original Gong Call Source (`gong_call_source`)
```sql
-- Key fields from gong_call_source
call_id (NUMBER)
url (STRING)
media (VARIANT) -- Pre-structured media object
duration_seconds (NUMBER)
title (STRING)
direction (STRING)
started_at (TIMESTAMP)
company_question_count (NUMBER)
non_company_question_count (NUMBER)
```

#### New Gong Cloud Calls (`gong_cloud_calls_source`)
```sql
-- Key fields from gong_cloud_calls_source
conversation_id (STRING) -- Different identifier structure
conversation_key (STRING) -- Primary joining field
title (STRING)
direction (STRING)
effective_start_datetime (TIMESTAMP_TZ)
question_company_count (NUMBER)
question_non_company_count (NUMBER)
call_spotlight (VARIANT) -- New AI-generated insights
call_spotlight_key_points (ARRAY)
browser_duration_sec (FLOAT) -- New granular metrics
presentation_duration_sec (FLOAT)
webcam_owner_duration_sec (FLOAT)
```

**Key Differences:**
- **Identifier Change**: `call_id` (NUMBER) → `conversation_id` (STRING) + `conversation_key` (STRING)
- **Enhanced AI Features**: New call spotlight fields with AI-generated insights
- **Granular Metrics**: Detailed duration tracking for different interaction types
- **Media Structure**: Media information moved to separate `call_recordings` table

### 2. User Data Structure

#### Original Gong Users Source (`gong_users_source`)
```sql
-- Key fields from gong_users_source
user_id (NUMBER)
first_name (STRING)
last_name (STRING)
email_address (STRING)
phone_number (STRING) -- Available in original
extension (STRING) -- Available in original
gong_connect_enabled (BOOLEAN)
meeting_consent_page_url (STRING) -- Available in original
manager_id (NUMBER)
```

#### New Gong Cloud Users (`gong_cloud_users_source`)
```sql
-- Key fields from gong_cloud_users_source
user_id (STRING) -- Type changed from NUMBER
first_name (STRING)
last_name (STRING)
email_address (STRING)
-- phone_number NOT AVAILABLE
-- extension NOT AVAILABLE
should_record_web_conference_calls (BOOLEAN) -- Replaces gong_connect_enabled
-- meeting_consent_page_url NOT AVAILABLE
manager_id (STRING) -- Type changed
time_zone (STRING) -- New field
locale (STRING) -- New field
licensed (BOOLEAN) -- New field
valid_from_datetime (TIMESTAMP_NTZ) -- New versioning
valid_to_datetime (TIMESTAMP_NTZ) -- New versioning
```

**Key Differences:**
- **Data Type Changes**: User IDs changed from NUMBER to STRING
- **Missing Fields**: Phone numbers, extensions, and meeting consent URLs not available
- **New Fields**: Time zone, locale, licensing status, and temporal versioning
- **Versioning**: Gong Cloud includes valid_from/valid_to for historical tracking

### 3. Tracker Data Structure

#### Original Gong Tracker Source (`gong_tracker_source`)
```sql
-- Key fields from gong_tracker_source
tracker_id (NUMBER)
tracker_name (STRING)
creator_user_id (NUMBER) -- Available
said_at (TIMESTAMP) -- Available
said_at_interval (NUMBER) -- Available
updater_user_id (NUMBER) -- Available
filter_query (STRING)
```

#### New Gong Cloud Trackers (`gong_cloud_trackers_source`)
```sql
-- Key fields from gong_cloud_trackers_source
tracker_id (STRING) -- Type changed
name (STRING) -- Field name changed
tracker_type (STRING) -- New field
keywords (STRING) -- New field
-- creator_user_id NOT AVAILABLE
-- said_at NOT AVAILABLE
-- said_at_interval NOT AVAILABLE
-- updater_user_id NOT AVAILABLE
```

**Key Differences:**
- **Missing Temporal Data**: Creation and update timestamps not available
- **Missing User Attribution**: Creator and updater user IDs not available
- **New Categorization**: Tracker type and keywords added for better organization

### 4. New Data Structures in Gong Cloud

#### Conversation-Centric Architecture
Gong Cloud introduces a conversation-centric data model with `conversation_key` as the primary joining field across tables:

```sql
-- New tables not available in original Gong
gong_cloud_conversations_source -- Core conversation metadata
gong_cloud_conversation_participants_source -- Participant details
gong_cloud_conversation_contexts_source -- CRM integration context
gong_cloud_conversation_trackers_source -- Tracker usage per conversation
```

#### Enhanced Analytics Tables
```sql
gong_cloud_interaction_stats_source -- Talk ratios, interactivity scores
gong_cloud_gong_usage_source -- Platform usage analytics
gong_cloud_deal_likelihood_scores_source -- AI-powered deal scoring
gong_cloud_forecast_submissions_source -- Sales forecasting data
gong_cloud_scorecard_answers_source -- Call scoring and evaluation
```

#### Granular Activity Tracking
```sql
gong_cloud_user_conversation_gong_activities_source -- User activity tracking
gong_cloud_meetings_source -- Meeting metadata
gong_cloud_emails_source -- Email interaction data
```

## Data Enrichment Requirements

### Original Gong Models
- **Pre-enriched**: Data came from API already joined and enriched
- **Simple Transformations**: Mostly type casting and field renaming
- **Direct Usage**: Could be used immediately in downstream models

### Gong Cloud Models
- **Raw Data**: Requires extensive joining and enrichment
- **Complex Transformations**: Multiple table joins needed to recreate original structure
- **Workspace Models**: Intermediate enrichment layer required (see `wk_gong_*_enriched` models)

## Migration Challenges and Solutions

### 1. Data Structure Complexity
**Challenge**: Moving from single enriched tables to multiple normalized tables
**Solution**: Created workspace models that join multiple Gong Cloud tables to recreate enriched datasets

### 2. Missing Fields
**Challenge**: Several fields from original models not available in Gong Cloud
**Solution**: 
- Used placeholder logic for unavailable fields
- Mapped similar functionality where possible (e.g., `should_record_web_conference_calls` → `gong_connect_enabled`)
- Added business logic to derive missing values from available data

### 3. Data Type Changes
**Challenge**: Key identifiers changed from NUMBER to STRING
**Solution**: Updated all downstream references and casting logic

### 4. Temporal Data Loss
**Challenge**: Some timestamp fields (creation dates, update times) not available
**Solution**: Used alternative timestamps or placeholder values with clear documentation

## Performance Implications

### Original Gong Models
- **Query Complexity**: Low - simple SELECT statements
- **Join Requirements**: Minimal - data pre-joined
- **Processing Time**: Fast - direct table access

### Gong Cloud Models
- **Query Complexity**: High - multiple table joins required
- **Join Requirements**: Extensive - 5-8 table joins per enriched model
- **Processing Time**: Slower - complex aggregations and JSON parsing

## Data Quality Considerations

### Advantages of Gong Cloud
1. **More Granular Data**: Detailed interaction metrics and AI insights
2. **Better Versioning**: Temporal tracking with valid_from/valid_to
3. **Enhanced Analytics**: New tables for forecasting, scoring, and usage analytics
4. **Conversation-Centric**: Better relationship modeling between entities

### Disadvantages of Gong Cloud
1. **Missing Fields**: Some original fields not available
2. **Complexity**: Requires more complex transformation logic
3. **Performance**: Slower query execution due to joins
4. **Maintenance**: More complex models require more maintenance

## Recommendations

### Immediate Actions
1. **Deploy Workspace Models**: Use the `wk_gong_*_enriched` models as intermediate layer
2. **Update Downstream Dependencies**: Gradually migrate downstream models to use workspace models
3. **Data Validation**: Implement comprehensive testing to ensure data consistency

### Long-term Strategy
1. **Performance Optimization**: Add appropriate indexes and materialization strategies
2. **Business Logic Refinement**: Customize placeholder logic based on business requirements
3. **Monitoring**: Implement data quality monitoring for the more complex transformation logic
4. **Documentation**: Maintain clear documentation of field mappings and business rules

### Migration Timeline
1. **Phase 1**: Deploy workspace models alongside existing models ✅
2. **Phase 2**: Update downstream dependencies to use workspace models
3. **Phase 3**: Validate data consistency and business logic
4. **Phase 4**: Deprecate original Gong API models
5. **Phase 5**: Remove original models after validation period

## Conclusion

The migration from Gong API-based models to Gong Cloud represents a significant architectural shift from enriched API data to raw, normalized database structures. While this introduces complexity in data transformation, it provides access to more granular data, enhanced AI features, and better analytics capabilities.

The key success factors for this migration are:
1. Proper implementation of the workspace enrichment layer
2. Careful validation of data consistency during transition
3. Performance optimization of the more complex join patterns
4. Clear documentation of field mappings and business logic changes

The new Gong Cloud architecture positions the data team for enhanced analytics capabilities while requiring more sophisticated data engineering practices.