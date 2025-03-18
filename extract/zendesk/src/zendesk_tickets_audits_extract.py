"""
Script to extract ticket audit data from Zendesk API.
"""

import logging
import os
import sys
import time
import json
from datetime import datetime, timedelta

import pandas as pd
import requests
from gitlabdata.orchestration_utils import dataframe_uploader, snowflake_engine_factory

# Set up logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
    handlers=[logging.StreamHandler(sys.stdout)],
)
logger = logging.getLogger("zendesk_ticket_audits_extraction")

# Get environment variables
ZENDESK_API_URL = os.environ.get("ZENDESK_API_URL")
ZENDESK_API_EMAIL = os.environ.get("ZENDESK_API_EMAIL")
ZENDESK_API_TOKEN = os.environ.get("ZENDESK_API_TOKEN")
EXECUTION_DATE = os.environ.get("EXECUTION_DATE")
NEXT_EXECUTION_DATE = os.environ.get("NEXT_EXECUTION_DATE")

# Check if we should do a full refresh
FULL_REFRESH = os.environ.get("FULL_REFRESH", "False").lower() in ("true", "1", "t")

# Get custom start date for full refresh (format: YYYY-MM-DD)
# This allows running a full refresh from a specific date rather than from the beginning
FULL_REFRESH_START_DATE = os.environ.get("FULL_REFRESH_START_DATE")

# Environment configuration dictionary
config_dict = os.environ.copy()

# Constants
MAX_RETRIES = 5
RETRY_WAIT_TIME = 60  # seconds to wait between retries
UPLOAD_THRESHOLD = (
    10000  # Number of records to accumulate before uploading to Snowflake
)
SCHEMA_NAME = "tap_zendesk"
TABLE_NAME = "ticket_audits"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"


def get_time_filter():
    """
    Create a time filter for the Zendesk API based on execution date and refresh mode
    Supports custom start date for full refresh

    Returns:
        tuple: (start_time, end_time) in the format required by Zendesk API
    """
    # If full refresh, use the custom start date if provided, otherwise use default
    if FULL_REFRESH:
        if FULL_REFRESH_START_DATE:
            try:
                # Parse the custom start date
                start_time = datetime.strptime(FULL_REFRESH_START_DATE, "%Y-%m-%d")
                logger.info(
                    "Full refresh - retrieving ticket audits from custom date: %s",
                    FULL_REFRESH_START_DATE,
                )
            except ValueError:
                logger.warning(
                    "Invalid FULL_REFRESH_START_DATE format: %s. Expected YYYY-MM-DD. Using default start date.",
                    FULL_REFRESH_START_DATE,
                )
                # Default to beginning of 2013 if custom date is invalid
                start_time = datetime(2013, 1, 1)
                logger.info(
                    "Full refresh mode, retrieving ticket audits from date: %s",
                    start_time.strftime("%Y-%m-%d"),
                )
        else:
            # Default to beginning of 2013 if no custom date
            start_time = datetime(2013, 1, 1)
            logger.info(
                "Full refresh mode - retrieving ticket audits from default date: %s",
                start_time.strftime("%Y-%m-%d"),
            )

        end_time = datetime.utcnow()
    else:
        logger.info("Incremental refresh mode - retrieving only recent ticket audits")
        if not EXECUTION_DATE or not NEXT_EXECUTION_DATE:
            # Default to last 24 hours if execution dates are not provided
            end_time = datetime.utcnow()
            start_time = end_time - timedelta(days=1)
        else:
            # Use Airflow execution dates
            start_time = datetime.strptime(EXECUTION_DATE, "%Y-%m-%d")
            end_time = datetime.strptime(NEXT_EXECUTION_DATE, "%Y-%m-%d")

    # Convert to Unix timestamp for Incremental API
    start_timestamp = int(start_time.timestamp())
    end_timestamp = int(end_time.timestamp())

    # Also create string versions for logging
    start_time_str = start_time.strftime("%Y-%m-%dT%H:%M:%SZ")
    end_time_str = end_time.strftime("%Y-%m-%dT%H:%M:%SZ")

    return start_time_str, end_time_str, start_timestamp, end_timestamp


def create_auth():
    """
    Create the authentication tuple for the Zendesk API

    Returns:
        tuple: (username, api_token)
    """
    if not ZENDESK_API_EMAIL or not ZENDESK_API_TOKEN:
        logger.error("Zendesk API credentials are not set")
        sys.exit(1)

    return (f"{ZENDESK_API_EMAIL}/token", ZENDESK_API_TOKEN)


def setup_target_table():
    """
    Set up the target table based on refresh mode.
    If full refresh, create or truncate a temp table.
    If incremental, use the main table directly.

    Returns:
        tuple: (schema_name, table_name, loader_engine)
    """
    loader_engine = snowflake_engine_factory(config_dict, "LOADER")
    target_schema = SCHEMA_NAME

    if FULL_REFRESH:
        # For full refresh, always use temporary table
        target_table = TEMP_TABLE_NAME
        logger.info(
            "Full refresh mode: Using temporary table %s.%s",
            target_schema,
            target_table,
        )

        with loader_engine.connect() as connection:
            # Check if temp table exists
            result = connection.execute(
                f"""
                SELECT COUNT(*)
                FROM INFORMATION_SCHEMA.TABLES
                WHERE TABLE_SCHEMA = '{target_schema}'
                AND TABLE_NAME = '{target_table}'
            """
            ).fetchone()

            if result[0] > 0:
                # Truncate existing temp table
                logger.info(
                    "Truncating existing temporary table %s.%s",
                    target_schema,
                    target_table,
                )
                connection.execute(f"TRUNCATE TABLE {target_schema}.{target_table}")
            else:
                # Create temp table like the main table
                logger.info(
                    "Creating temporary table %s.%s", target_schema, target_table
                )
                connection.execute(
                    f"""
                    CREATE TABLE IF NOT EXISTS {target_schema}.{target_table}
                    LIKE {target_schema}.{TABLE_NAME}
                """
                )
    else:
        # For incremental refresh, use the main table directly
        target_table = TABLE_NAME
        logger.info(
            "Incremental refresh mode: Using main table %s.%s",
            target_schema,
            target_table,
        )

    return target_schema, target_table, loader_engine


def swap_tables(loader_engine):
    """
    Swap the temporary table with the main table

    Args:
        loader_engine: Snowflake engine for executing SQL
    """
    if not FULL_REFRESH:
        # No need to swap for incremental updates
        return

    try:
        logger.info("Starting table swap: %s -> %s", TEMP_TABLE_NAME, TABLE_NAME)

        with loader_engine.connect() as connection:
            connection.execute(f"USE SCHEMA {SCHEMA_NAME}")
            # Begin transaction
            connection.execute("BEGIN")

            # Rename existing table to _old
            logger.info("Renaming %s to %s_old", TABLE_NAME, TABLE_NAME)
            connection.execute(
                f"""
                ALTER TABLE {SCHEMA_NAME}.{TABLE_NAME} 
                RENAME TO {TABLE_NAME}_old
            """
            )

            # Rename temp table to main table
            logger.info("Renaming %s to %s", TEMP_TABLE_NAME, TABLE_NAME)
            connection.execute(
                f"""
                ALTER TABLE {SCHEMA_NAME}.{TEMP_TABLE_NAME}
                RENAME TO {TABLE_NAME}
            """
            )

            # Drop old table
            logger.info("Dropping %s_old", TABLE_NAME)
            connection.execute(
                f"""
                DROP TABLE {SCHEMA_NAME}.{TABLE_NAME}_old
            """
            )

            # Commit transaction
            connection.execute("COMMIT")

            logger.info("Table swap completed successfully")
    except Exception as swap_error:
        logger.error("Error during table swap: %s", str(swap_error))

        # Try to rollback
        try:
            with loader_engine.connect() as connection:
                connection.execute("ROLLBACK")
                logger.info("Transaction rolled back")
        except Exception as rollback_error:
            logger.error("Error during rollback: %s", str(rollback_error))

        sys.exit(1)


def fetch_audit_page(next_page_url, params, auth, page_count):
    """
    Fetch a single page of ticket audits from the Zendesk API

    Args:
        next_page_url (str): URL for the next page, if any
        params (dict): Parameters for the API request
        auth (tuple): Authentication tuple
        page_count (int): Current page count

    Returns:
        tuple: (audits, next_page_url, success)
    """
    logger.info("Retrieving page %s of ticket audits", page_count)
    retry_count = 0
    success = False
    audits = []

    base_url = f"{ZENDESK_API_URL}/api/v2/ticket_audits.json"

    while not success and retry_count < MAX_RETRIES:
        try:
            # Use next_page_url if available, otherwise use base URL with params
            if next_page_url:
                response = requests.get(next_page_url, auth=auth)
            else:
                response = requests.get(base_url, params=params, auth=auth)

            response.raise_for_status()
            data = response.json()

            # Get audits from this page
            audits = data.get("audits", [])
            next_page_url = data.get("next_page")

            success = True

        except requests.exceptions.RequestException as request_error:
            retry_count += 1
            logger.warning(
                "Error fetching ticket audits: %s. Retry %s/%s",
                str(request_error),
                retry_count,
                MAX_RETRIES,
            )

            if retry_count >= MAX_RETRIES:
                logger.error("Max retries reached. Moving on.")
                return [], None, False

            # Sleep before retrying
            time.sleep(RETRY_WAIT_TIME)

    return audits, next_page_url, success


def filter_audits_by_timestamp(audits, end_timestamp):
    """
    Filter audits by end timestamp

    Args:
        audits (list): List of audits
        end_timestamp (int): End timestamp

    Returns:
        list: Filtered audits
    """
    filtered_audits = []
    for audit in audits:
        created_at = audit.get("created_at")
        if created_at:
            created_time = datetime.strptime(created_at, "%Y-%m-%dT%H:%M:%SZ")
            created_timestamp = int(created_time.timestamp())

            if created_timestamp <= end_timestamp:
                filtered_audits.append(audit)

    return filtered_audits


def process_audits(audits):
    """
    Process audits into a format suitable for Snowflake.
    Filters and structures event data according to specified requirements.

    Args:
        audits (list): List of audit dictionaries

    Returns:
        pd.DataFrame: Processed DataFrame with filtered events
    """
    logger.info("Processing %s ticket audits", len(audits))

    if not audits:
        logger.warning("No audit data to process")
        return pd.DataFrame()

    # For large audit volumes, process in chunks
    if len(audits) > 5000:
        return process_audits_in_chunks(audits)

    import json

    output_list = []
    for audit in audits:
        author_id = audit.get("author_id")
        created_at = audit.get("created_at")
        audit_id = audit.get("id")
        ticket_id = audit.get("ticket_id")
        via = audit.get("via")
        events = audit.get("events", [])

        events_out = []
        # Filter and transform events
        for event in events:
            if "field_name" in event:
                # Only include specific field names we're interested in
                if event.get("field_name") in ("sla_policy", "priority", "is_public"):
                    field_name = event.get("field_name") or "null"
                    event_type = event.get("type") or "null"
                    value = event.get("value") or "null"
                    field_id = event.get("id") or "null"

                    event_record = {
                        "id": field_id,
                        "value": value,
                        "type": event_type,
                        "field_name": field_name,
                    }
                    events_out.append(event_record)

        # Ensure we have at least one event entry, even if empty
        if len(events_out) == 0:
            events_out = [{}]

        # Convert events to JSON string
        events_out_json = json.dumps(events_out)

        # Create the row list
        row_list = [
            author_id,
            created_at,
            events_out_json,
            audit_id,
            ticket_id,
            via,
        ]
        output_list.append(row_list)

    # Create output DataFrame
    output_df = pd.DataFrame(
        output_list,
        columns=[
            "author_id",
            "created_at",
            "events",
            "id",
            "ticket_id",
            "via",
        ],
    )

    logger.info("Processed %s audit records with filtered events", len(output_df))
    return output_df


def process_audits_in_chunks(audits):
    """
    Process audits in chunks to avoid memory issues with large datasets

    Args:
        audits (list): List of audit dictionaries

    Returns:
        pd.DataFrame: Processed DataFrame
    """
    logger.info("Processing %s audits in chunks", len(audits))
    chunk_size = 1000
    all_processed_dfs = []

    for i in range(0, len(audits), chunk_size):
        chunk = audits[i : i + chunk_size]
        logger.info(
            "Processing chunk %s/%s (%s audits)",
            i // chunk_size + 1,
            (len(audits) + chunk_size - 1) // chunk_size,
            len(chunk),
        )

        # Process this chunk
        processed_chunk = process_audits(chunk)
        if not processed_chunk.empty:
            all_processed_dfs.append(processed_chunk)

        logger.info("Completed processing chunk %s", i // chunk_size + 1)

    # Combine all processed chunks
    if all_processed_dfs:
        result_df = pd.concat(all_processed_dfs, ignore_index=True)
        logger.info(
            "Combined %s chunks into final dataframe of %s records",
            len(all_processed_dfs),
            len(result_df),
        )
        return result_df

    return pd.DataFrame()


def upload_to_snowflake(df_audits, target_schema, target_table, loader_engine):
    """
    Upload processed audit data to Snowflake

    Args:
        df_audits (pd.DataFrame): DataFrame of processed audits
        target_schema (str): Target schema name
        target_table (str): Target table name
        loader_engine: Snowflake engine
    """
    if df_audits.empty:
        logger.warning("No data to upload to Snowflake")
        return 0

    try:
        logger.info(
            "Uploading %s records to %s.%s", len(df_audits), target_schema, target_table
        )

        # For large dataframes, upload in chunks to avoid timeouts
        if len(df_audits) > 5000:
            logger.info("Uploading %s records to Snowflake in chunks", len(df_audits))
            chunk_size = 5000
            total_uploaded = 0

            for i in range(0, len(df_audits), chunk_size):
                chunk = df_audits.iloc[i : i + chunk_size]
                logger.info(
                    "Uploading chunk %s/%s (%s records)",
                    i // chunk_size + 1,
                    (len(df_audits) + chunk_size - 1) // chunk_size,
                    len(chunk),
                )

                dataframe_uploader(
                    chunk,
                    loader_engine,
                    table_name=target_table,
                    schema=target_schema,
                    if_exists="append",
                    add_uploaded_at=True,
                )

                total_uploaded += len(chunk)
                logger.info("Completed uploading chunk %s", i // chunk_size + 1)

            logger.info(
                "Successfully uploaded %s audit records to %s.%s",
                total_uploaded,
                target_schema,
                target_table,
            )
            return total_uploaded
        else:
            # Upload data to Snowflake using existing utility
            dataframe_uploader(
                df_audits,
                loader_engine,
                table_name=target_table,
                schema=target_schema,
                if_exists="append",
                add_uploaded_at=True,
            )

            logger.info(
                "Successfully uploaded %s audit records to %s.%s",
                len(df_audits),
                target_schema,
                target_table,
            )
            return len(df_audits)

    except Exception as upload_error:
        logger.error("Error uploading to Snowflake: %s", str(upload_error))
        return 0


def get_all_ticket_audits(
    start_time_str,
    end_time_str,
    start_timestamp,
    end_timestamp,
    auth,
    target_schema,
    target_table,
    loader_engine,
):
    """
    Get ALL ticket audits within a specific time range and load to Snowflake

    Args:
        start_time_str (str): Start time in Zendesk API format (for logging)
        end_time_str (str): End time in Zendesk API format (for logging)
        start_timestamp (int): Start time as Unix timestamp
        end_timestamp (int): End time as Unix timestamp
        auth (tuple): Authentication tuple (username, api_token)
        target_schema (str): Target schema name
        target_table (str): Target table name
        loader_engine: Snowflake engine

    Returns:
        int: Number of audit records uploaded
    """
    logger.info(
        "Retrieving ALL ticket audits between %s and %s", start_time_str, end_time_str
    )

    accumulated_audits = []
    total_uploaded = 0

    # Parameters for initial API call
    params = {
        "start_time": start_timestamp,
        "sort_by": "created_at",
        "sort_order": "asc",
    }

    next_page = True
    next_page_url = None
    page_count = 0
    empty_pages_count = 0
    MAX_EMPTY_PAGES = 3  # Maximum number of consecutive empty pages before stopping

    # Process each page from the API
    while next_page:
        # Fetch a page of audits
        audits, next_page_url, success = fetch_audit_page(
            next_page_url, params, auth, page_count + 1
        )

        if not success:
            next_page = False
            continue

        page_count += 1

        # Filter by end timestamp
        filtered_audits = filter_audits_by_timestamp(audits, end_timestamp)

        # Check if we got any audits after filtering
        if len(filtered_audits) == 0:
            empty_pages_count += 1
            logger.info(
                "Retrieved 0 audits (Page %s). Empty pages in a row: %s",
                page_count,
                empty_pages_count,
            )

            # If we've hit our limit of empty pages, stop
            if empty_pages_count >= MAX_EMPTY_PAGES:
                logger.info(
                    "Received %s empty pages in a row. Stopping extraction.",
                    MAX_EMPTY_PAGES,
                )
                next_page = False
                continue
        else:
            # Reset empty pages counter when we find data
            empty_pages_count = 0

            # Add to our collection
            accumulated_audits.extend(filtered_audits)

            logger.info(
                "Retrieved %s audits (Page %s). Total accumulated: %s",
                len(filtered_audits),
                page_count,
                len(accumulated_audits),
            )

        # If we've accumulated enough audits, process and upload them
        if len(accumulated_audits) >= UPLOAD_THRESHOLD:
            logger.info(
                "Reached upload threshold of %s audits. Processing and uploading batch.",
                UPLOAD_THRESHOLD,
            )

            # Process audits
            df_audits = process_audits(accumulated_audits)

            # Upload to Snowflake
            uploaded_count = upload_to_snowflake(
                df_audits, target_schema, target_table, loader_engine
            )

            # Update metrics
            total_uploaded += uploaded_count
            logger.info(
                "Uploaded %s audit records. Total uploaded so far: %s",
                uploaded_count,
                total_uploaded,
            )

            # Clear accumulated audits to free memory
            accumulated_audits = []

        # Check if we're done
        if not next_page_url:
            next_page = False
            logger.info("No more pages to fetch")
        else:
            logger.info("Found next page URL")

        # Sleep between pages to avoid rate limiting
        time.sleep(1)

    # Process and upload any remaining audits
    if accumulated_audits:
        logger.info(
            "Processing and uploading final batch of %s audits", len(accumulated_audits)
        )

        # Process audits
        df_audits = process_audits(accumulated_audits)

        # Upload to Snowflake
        uploaded_count = upload_to_snowflake(
            df_audits, target_schema, target_table, loader_engine
        )

        # Update metrics
        total_uploaded += uploaded_count
        logger.info(
            "Uploaded final batch of %s audit records. Total uploaded: %s",
            uploaded_count,
            total_uploaded,
        )

    logger.info("Total audit records uploaded to Snowflake: %s", total_uploaded)
    return total_uploaded


def main():
    """
    Main function to orchestrate the ticket audit extraction and loading process
    """
    logger.info("Starting Zendesk ticket audits extraction and loading")

    # Log execution mode details
    if FULL_REFRESH:
        if FULL_REFRESH_START_DATE:
            logger.info(
                "Full refresh mode: TRUE (from custom date: %s)",
                FULL_REFRESH_START_DATE,
            )
        else:
            logger.info("Full refresh mode: TRUE (from default date)")
    else:
        logger.info("Full refresh mode: FALSE (incremental mode)")

    # Get time filter for the API query
    start_time_str, end_time_str, start_timestamp, end_timestamp = get_time_filter()

    # Create authentication for API calls
    auth = create_auth()

    # Set up target table (temporary for full refresh or main table for incremental)
    target_schema, target_table, loader_engine = setup_target_table()

    logger.info(
        "Extracting ticket audits between %s and %s", start_time_str, end_time_str
    )

    # Get ALL ticket audits and load to target table
    total_uploaded = get_all_ticket_audits(
        start_time_str,
        end_time_str,
        start_timestamp,
        end_timestamp,
        auth,
        target_schema,
        target_table,
        loader_engine,
    )

    if total_uploaded > 0:
        logger.info(
            "Completed extraction with %s audit records uploaded", total_uploaded
        )
    else:
        logger.info("No audit records found to process")

    # If full refresh, swap temp table with the main table
    if FULL_REFRESH:
        swap_tables(loader_engine)

    logger.info("Zendesk ticket audits extraction and loading completed successfully")


if __name__ == "__main__":
    main()
