/*
| Column Name           | Data Type     | Description                                                                                  |
| --------------------- | ------------- | -------------------------------------------------------------------------------------------- |
| START_TIME            | TIMESTAMP_LTZ | Start of the specified time range.                                                           |
| END_TIME              | TIMESTAMP_LTZ | End of the specified time range.                                                             |
| CREDITS_USED          | NUMBER        | Number of credits billed for automatic clustering during the START_TIME and END_TIME window. |
| NUM_BYTES_RECLUSTERED | NUMBER        | Number of bytes reclustered during the START_TIME and END_TIME window.                       |
| NUM_ROWS_RECLUSTERED  | NUMBER        | Number of rows reclustered during the START_TIME and END_TIME window.                        |
| TABLE_ID              | NUMBER        | Internal/system-generated identifier for the table.                                          |
| TABLE_NAME            | TEXT          | Name of the table.                                                                           |
| SCHEMA_ID             | NUMBER        | Internal/system-generated identifier for the schema that contains the table.                 |
| SCHEMA_NAME           | TEXT          | Name of the schema that contains the table.                                                  |
| DATABASE_ID           | NUMBER        | Internal/system-generated identifier for the database that contains the table.               |
| DATABASE_NAME         | TEXT          | Name of the database that contains the table.                                                |
| INSTANCE_ID           | NUMBER        | Internal/system-generated identifier for the instance which the object belongs to.           |
*/


WITH source AS (

  SELECT *
  FROM {{ source('snowflake_account_usage', 'automatic_clustering_history') }}

),

renamed AS (
SELECT
    start_time::TIMESTAMP         AS clustering_start_at,
    end_time::TIMESTAMP           AS clustering_end_at,
    credits_used::NUMBER          AS credits_used,
    num_bytes_reclustered::NUMBER AS bytes_reclustered,
    num_rows_reclustered::NUMBER  AS rows_reclustered,
    table_id::NUMBER              AS table_id,
    table_name::VARCHAR           AS table_name,
    schema_id::NUMBER             AS schema_id,
    schema_name::VARCHAR          AS schema_name,
    database_id::NUMBER           AS database_id,
    database_name::VARCHAR        AS database_name,
    instance_id::NUMBER           AS instance_id,
    LOWER(database_name || '.' || schema_name || '.' || table_name) AS full_table_name
FROM source

)

SELECT *
FROM renamed
