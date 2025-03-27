"""
Script to extract ticket audit data from Zendesk API and load directly to Snowflake.
Uses cursor-based pagination for reliable extraction of all records.
Stores cursor in Airflow XCom for subsequent incremental runs.
"""

import json
import os
import time
import argparse
import sys
import requests
import pandas as pd
from zendesk_utils import (
    MAX_EMPTY_PAGES,
    SCHEMA_NAME,
    UPLOAD_THRESHOLD,
    create_auth,
    filter_items_by_timestamp,
    get_logger,
    get_time_filter,
    swap_tables,
    log_upload_summary,
    setup_target_table,
    upload_to_snowflake,
)

# Set up logger
logger = get_logger("zendesk_ticket_audits_extraction")

# Get environment variables
ZENDESK_API_URL = os.environ.get("ZENDESK_API_URL")
ZENDESK_API_EMAIL = os.environ.get("ZENDESK_API_EMAIL")
ZENDESK_API_TOKEN = os.environ.get("ZENDESK_API_TOKEN")
EXECUTION_DATE = os.environ.get("EXECUTION_DATE")
NEXT_EXECUTION_DATE = os.environ.get("NEXT_EXECUTION_DATE")

# Check if we should do a full refresh
FULL_REFRESH = os.environ.get("FULL_REFRESH", "False").lower() in ("true", "1", "t")

# Get custom start date for full refresh (format: YYYY-MM-DD)
FULL_REFRESH_START_DATE = os.environ.get("FULL_REFRESH_START_DATE")

# Environment configuration dictionary
config_dict = os.environ.copy()

# Constants
TABLE_NAME = "ticket_audits"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"

# Define column names once to avoid repetition and ensure consistency
AUDIT_COLUMNS = [
    "author_id",
    "created_at",
    "events",
    "id",
    "ticket_id",
    "via",
]

# Define fields to filter in events
EVENT_FIELDS_TO_INCLUDE = ["sla_policy", "priority", "is_public"]


def parse_args():
    """Parse command line arguments."""
    parser = argparse.ArgumentParser(description="Extract Zendesk ticket audit data")
    parser.add_argument(
        "--save_cursor",
        type=str,
        default="true",
        help="Whether to save cursor for next run (true/false)",
    )
    parser.add_argument(
        "--use_saved_cursor",
        type=str,
        default="true",
        help="Whether to use saved cursor for this run (true/false)",
    )
    parser.add_argument(
        "--cursor",
        type=str,
        default="",
        help="Previously saved cursor to use for this run",
    )
    return parser.parse_args()


def process_audits_direct(audits):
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

    output_list = []
    for audit in audits:
        # Extract fields using dictionary comprehension with fallback to None
        audit_data = {
            column.lower(): audit.get(column.lower())
            for column in AUDIT_COLUMNS
            if column != "events"
        }

        events = audit.get("events", [])
        events_out = []

        # Filter and transform events
        for event in events:
            if (
                "field_name" in event
                and event.get("field_name") in EVENT_FIELDS_TO_INCLUDE
            ):
                # Create event record with fallback to "null" for None values
                event_record = {
                    "id": event.get("id") or "null",
                    "value": event.get("value") or "null",
                    "type": event.get("type") or "null",
                    "field_name": event.get("field_name") or "null",
                }
                events_out.append(event_record)

        # Ensure we have at least one event entry, even if empty
        if len(events_out) == 0:
            events_out = [{}]

        # Convert events to JSON string
        audit_data["events"] = json.dumps(events_out)

        # Create the row list in the same order as AUDIT_COLUMNS
        row_list = [audit_data.get(col.lower()) for col in AUDIT_COLUMNS]
        output_list.append(row_list)

    # Create output DataFrame using AUDIT_COLUMNS
    output_df = pd.DataFrame(output_list, columns=AUDIT_COLUMNS)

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
        processed_chunk = process_audits_direct(chunk)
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


def fetch_audits_page(logger, cursor, auth, page_count):
    """
    Fetch a single page of audits using cursor-based pagination

    Args:
        logger: Logger instance
        cursor: Pagination cursor (or None for first page)
        auth: Authentication tuple
        page_count: Current page count for logging

    Returns:
        tuple: (audits, next_cursor, success)
    """
    base_url = f"{ZENDESK_API_URL}/api/v2/ticket_audits.json"

    # Set up parameters
    params = {"page[size]": 100}
    if cursor:
        params["page[after]"] = cursor

    logger.info(f"Fetching page {page_count} of audits with params: {params}")

    retry_count = 0
    max_retries = 3
    success = False

    while not success and retry_count < max_retries:
        try:
            response = requests.get(base_url, params=params, auth=auth, timeout=60)
            response.raise_for_status()
            data = response.json()

            # Extract audits
            audits = data.get("audits", [])

            # Extract pagination metadata
            meta = data.get("meta", {})
            next_cursor = meta.get("after_cursor")

            logger.info(f"Retrieved {len(audits)} audits (Page {page_count})")
            logger.info(f"Next cursor: {next_cursor}")

            return audits, next_cursor, True

        except requests.exceptions.RequestException as e:
            retry_count += 1
            logger.warning(
                f"Error fetching audits page {page_count}: {str(e)}. Retry {retry_count}/{max_retries}"
            )

            if retry_count >= max_retries:
                logger.error("Max retries reached. Moving on.")
                return [], None, False

            # Sleep before retrying
            time.sleep(30)

    return [], None, False


def get_all_ticket_audits(
    start_timestamp,
    end_timestamp,
    auth,
    target_schema,
    target_table,
    loader_engine,
    initial_cursor=None,
):
    """
    Get ALL ticket audits within a specific time range using cursor-based pagination

    Args:
        start_timestamp: Start time as Unix timestamp
        end_timestamp: End time as Unix timestamp
        auth: Authentication tuple
        target_schema: Target schema name
        target_table: Target table name
        loader_engine: Database engine for Snowflake
        initial_cursor: Cursor from previous run to resume from

    Returns:
        dict: Dictionary with total uploaded count and last cursor
    """
    accumulated_audits = []
    total_uploaded = 0
    empty_pages_count = 0

    # Track pagination with cursors
    after_cursor = initial_cursor
    has_more = True
    page_count = 0

    # Process each page from the API
    while has_more:
        page_count += 1

        # Fetch a page of audits
        audits, next_cursor, success = fetch_audits_page(
            logger, after_cursor, auth, page_count
        )

        if not success:
            has_more = False
            continue

        # Update cursor for next iteration
        after_cursor = next_cursor
        has_more = after_cursor is not None

        # Filter by end timestamp if needed
        if end_timestamp:
            filtered_audits = filter_items_by_timestamp(
                audits, end_timestamp, "created_at"
            )
            if len(filtered_audits) != len(audits):
                logger.info(
                    f"Filtered from {len(audits)} to {len(filtered_audits)} audits within time range"
                )
        else:
            filtered_audits = audits

        # Check if we got any audits after filtering
        if len(filtered_audits) == 0:
            empty_pages_count += 1
            logger.info(
                f"Retrieved 0 audits after filtering (Page {page_count}). Empty pages in a row: {empty_pages_count}"
            )

            # If we've hit our limit of empty pages, stop
            if empty_pages_count >= MAX_EMPTY_PAGES:
                logger.info(
                    f"Received {MAX_EMPTY_PAGES} empty pages in a row. Stopping extraction."
                )
                has_more = False
                continue
        else:
            # Reset empty pages counter when we find data
            empty_pages_count = 0

            # Add to our collection
            accumulated_audits.extend(filtered_audits)

            logger.info(
                f"Retrieved {len(filtered_audits)} audits (Page {page_count}). Total accumulated: {len(accumulated_audits)}"
            )

        # If we've accumulated enough audits, process and upload them
        if len(accumulated_audits) >= UPLOAD_THRESHOLD:
            logger.info(
                f"Reached upload threshold of {UPLOAD_THRESHOLD} audits. Processing and uploading batch."
            )

            # Process audits
            df_audits = process_audits_direct(accumulated_audits)

            # Upload to Snowflake using utility function
            uploaded_count = upload_to_snowflake(
                logger, df_audits, target_schema, target_table, loader_engine
            )

            total_uploaded += uploaded_count
            log_upload_summary(logger, uploaded_count, total_uploaded)

            accumulated_audits = []

        # Sleep between pages to avoid rate limiting
        time.sleep(1)

    # Process and upload any remaining audits
    if accumulated_audits:
        logger.info(
            f"Processing and uploading final batch of {len(accumulated_audits)} audits"
        )

        df_audits = process_audits_direct(accumulated_audits)

        uploaded_count = upload_to_snowflake(
            logger, df_audits, target_schema, target_table, loader_engine
        )

        total_uploaded += uploaded_count
        log_upload_summary(logger, uploaded_count, total_uploaded)

    logger.info(f"Total audit records uploaded to Snowflake: {total_uploaded}")

    return {"audit_records_count": total_uploaded, "last_cursor": after_cursor}


def main():
    """
    Main function to orchestrate the ticket audit extraction and loading process
    """
    logger.info("Starting Zendesk ticket audits extraction and loading")

    # Parse command line arguments
    args = parse_args()
    save_cursor = args.save_cursor.lower() == "true"
    use_saved_cursor = args.use_saved_cursor.lower() == "true"
    input_cursor = args.cursor if args.cursor else None

    # Log execution mode details
    if FULL_REFRESH:
        if FULL_REFRESH_START_DATE:
            logger.info(
                "Full refresh mode: TRUE (from custom date: %s)",
                FULL_REFRESH_START_DATE,
            )
        else:
            logger.info("Full refresh mode: TRUE (from default date)")

        # Don't use cursor in full refresh mode
        use_saved_cursor = False
        input_cursor = None
    else:
        logger.info("Full refresh mode: FALSE (incremental mode)")

        # Log cursor settings
        logger.info(f"Save cursor: {save_cursor}")
        logger.info(f"Use saved cursor: {use_saved_cursor}")

        if use_saved_cursor and input_cursor:
            logger.info(
                f"Using saved cursor: {input_cursor[:50]}..."
                if len(input_cursor or "") > 50
                else input_cursor
            )
        elif use_saved_cursor:
            logger.info("Use saved cursor is TRUE but no cursor was provided")

    # Get time filter for the API query
    start_time_str, end_time_str, start_timestamp, end_timestamp = get_time_filter(
        logger,
        FULL_REFRESH,
        FULL_REFRESH_START_DATE,
        EXECUTION_DATE,
        NEXT_EXECUTION_DATE,
    )

    # Create authentication for API calls
    auth = create_auth(logger, ZENDESK_API_EMAIL, ZENDESK_API_TOKEN)

    # Set up target table using utility function
    target_schema, target_table, loader_engine = setup_target_table(
        logger, config_dict, SCHEMA_NAME, TABLE_NAME, TEMP_TABLE_NAME, FULL_REFRESH
    )

    # Get ALL ticket audits and load to target table
    result = get_all_ticket_audits(
        start_timestamp,
        end_timestamp,
        auth,
        target_schema,
        target_table,
        loader_engine,
        initial_cursor=input_cursor if use_saved_cursor else None,
    )

    total_uploaded = result.get("audit_records_count", 0)
    last_cursor = result.get("last_cursor")

    if total_uploaded > 0:
        logger.info(
            "Completed extraction with %s audit records uploaded", total_uploaded
        )
    else:
        logger.info("No audit records found to process")

    # Log the final cursor value
    if last_cursor:
        logger.info("Final cursor value: %s", last_cursor)

    # If full refresh, swap temp table with the main table using utility function
    if FULL_REFRESH:
        swap_tables(
            logger,
            loader_engine,
            SCHEMA_NAME,
            TABLE_NAME,
            TEMP_TABLE_NAME,
            FULL_REFRESH,
        )

    logger.info("Zendesk ticket audits extraction and loading completed successfully")

    # Return the result as JSON for Airflow XCom
    print(
        json.dumps({"audit_records_count": total_uploaded, "last_cursor": last_cursor})
    )
    return result


if __name__ == "__main__":
    result = main()
    sys.exit(0)
