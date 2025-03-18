"""
Script to extract ticket audit data from Zendesk API and load directly to Snowflake.
Uses the efficient pagination for reliable extraction.
Supports full refresh from a specific start date.
Automatically uses temporary table with final swap for full refreshes.
"""

import os
import sys
import time
import json
from datetime import datetime

import pandas as pd
import requests
from gitlabdata.orchestration_utils import dataframe_uploader

from zendesk_utils import (
    get_logger,
    get_time_filter,
    create_auth,
    setup_target_table,
    swap_tables,
    upload_to_snowflake,
    fetch_api_page,
    filter_items_by_timestamp,
    MAX_EMPTY_PAGES,
    UPLOAD_THRESHOLD,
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
# This allows running a full refresh from a specific date rather than from the beginning
FULL_REFRESH_START_DATE = os.environ.get("FULL_REFRESH_START_DATE")

# Environment configuration dictionary
config_dict = os.environ.copy()

# Constants
SCHEMA_NAME = "tap_zendesk"
TABLE_NAME = "ticket_audits"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"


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
    empty_pages_count = 0

    # Parameters for initial API call
    params = {
        "start_time": start_timestamp,
        "sort_by": "created_at",
        "sort_order": "asc",
    }

    next_page = True
    next_page_url = None
    page_count = 0

    # Process each page from the API
    while next_page:
        # Fetch a page of audits
        audits, next_page_url, success = fetch_api_page(
            logger,
            next_page_url,
            f"{ZENDESK_API_URL}/api/v2/ticket_audits.json",
            params,
            auth,
            page_count + 1,
            "audit",
        )

        if not success:
            next_page = False
            continue

        page_count += 1

        # Filter by end timestamp
        filtered_audits = filter_items_by_timestamp(audits, end_timestamp, "created_at")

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
                logger, df_audits, target_schema, target_table, loader_engine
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
            logger, df_audits, target_schema, target_table, loader_engine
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
    start_time_str, end_time_str, start_timestamp, end_timestamp = get_time_filter(
        logger,
        FULL_REFRESH,
        FULL_REFRESH_START_DATE,
        EXECUTION_DATE,
        NEXT_EXECUTION_DATE,
    )

    # Create authentication for API calls
    auth = create_auth(logger, ZENDESK_API_EMAIL, ZENDESK_API_TOKEN)

    # Set up target table (temporary for full refresh or main table for incremental)
    target_schema, target_table, loader_engine = setup_target_table(
        logger, config_dict, SCHEMA_NAME, TABLE_NAME, TEMP_TABLE_NAME, FULL_REFRESH
    )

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
        swap_tables(
            logger,
            loader_engine,
            SCHEMA_NAME,
            TABLE_NAME,
            TEMP_TABLE_NAME,
            FULL_REFRESH,
        )

    logger.info("Zendesk ticket audits extraction and loading completed successfully")


if __name__ == "__main__":
    main()
