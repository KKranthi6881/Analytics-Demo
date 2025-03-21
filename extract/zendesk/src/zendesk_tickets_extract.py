"""
Script to extract tickets data from Zendesk API and load directly to Snowflake.
Uses the Cursor-based Incremental Export API for reliable ticket extraction.
Supports full refresh from a specific start date.
Automatically uses temporary table with final swap for full refreshes.
Implements cursor storage via Airflow XCom for efficient incremental extraction.
"""

import argparse
import json
import os
import sys
import time

import pandas as pd
import requests
from gitlabdata.orchestration_utils import dataframe_uploader
from zendesk_utils import (
    MAX_EMPTY_PAGES,
    SCHEMA_NAME,
    UPLOAD_THRESHOLD,
    create_auth,
    fetch_api_page,
    filter_items_by_timestamp,
    get_logger,
    get_time_filter,
    setup_target_table,
    swap_tables,
    upload_to_snowflake,
)

# Set up logger
logger = get_logger("zendesk_tickets_extraction")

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
TABLE_NAME = "tickets"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"

# Define column names once to avoid repetition and ensure consistency
TICKET_COLUMNS = [
    "ALLOW_ATTACHMENTS",
    "ALLOW_CHANNELBACK",
    "ASSIGNEE_ID",
    "BRAND_ID",
    "COLLABORATOR_IDS",
    "CREATED_AT",
    "CUSTOM_FIELDS",
    "DESCRIPTION",
    "DUE_AT",
    "EMAIL_CC_IDS",
    "EXTERNAL_ID",
    "FOLLOWER_IDS",
    "FOLLOWUP_IDS",
    "FORUM_TOPIC_ID",
    "GENERATED_TIMESTAMP",
    "GROUP_ID",
    "HAS_INCIDENTS",
    "ID",
    "IS_PUBLIC",
    "ORGANIZATION_ID",
    "PRIORITY",
    "PROBLEM_ID",
    "RECIPIENT",
    "REQUESTER_ID",
    "SATISFACTION_RATING",
    "SHARING_AGREEMENT_IDS",
    "STATUS",
    "SUBJECT",
    "SUBMITTER_ID",
    "TAGS",
    "TICKET_FORM_ID",
    "TYPE",
    "UPDATED_AT",
    "URL",
    "VIA",
]


def parse_args():
    """Parse command line arguments."""
    parser = argparse.ArgumentParser(description="Extract Zendesk ticket data")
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


def get_custom_field_values(auth):
    """
    Get custom field values for the Transaction issue type field

    Args:
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of custom field values
    """
    logger.info("Retrieving custom field values")
    custom_field_values = []

    try:
        # Get the ticket field with ID 360020421853 (Transaction issue type)
        url = f"{ZENDESK_API_URL}/api/v2/ticket_fields/360020421853.json"

        response = requests.get(
            url, auth=auth, headers={"Content-Type": "application/json"}
        )

        response.raise_for_status()
        data = response.json()
        ticket_field = data.get("ticket_field", {})

        # Extract custom field options
        custom_field_options = ticket_field.get("custom_field_options", [])

        if custom_field_options:
            for option in custom_field_options:
                if "value" in option:
                    custom_field_values.append(option["value"])

            logger.info("Retrieved %s custom field values", len(custom_field_values))
        else:
            logger.info("No custom field options found for Transaction issue type")

    except requests.exceptions.RequestException as request_error:
        logger.warning("Error fetching custom field values: %s", str(request_error))
        logger.info("Continuing without custom field values")

    return custom_field_values


def get_incremental_tickets(
    start_time_str,
    end_time_str,
    start_timestamp,
    end_timestamp,
    auth,
    target_schema,
    target_table,
    loader_engine,
    cursor=None,
):
    """
    Get ALL tickets updated within a specific time range using cursor-based incremental exports
    More efficient than time-based incremental export

    Args:
        start_time_str (str): Start time in Zendesk API format (for logging)
        end_time_str (str): End time in Zendesk API format (for logging)
        start_timestamp (int): Start time as Unix timestamp
        end_timestamp (int): End time as Unix timestamp
        auth (tuple): Authentication tuple (username, api_token)
        target_schema (str): Target schema name
        target_table (str): Target table name
        loader_engine: Snowflake engine
        cursor (str, optional): Cursor from previous extraction to resume from

    Returns:
        dict: Dictionary containing list of ticket IDs and the last cursor value
    """
    logger.info(
        "Retrieving ALL tickets between %s and %s using cursor-based incremental exports",
        start_time_str,
        end_time_str,
    )

    ticket_ids = []
    accumulated_tickets = []
    total_uploaded = 0
    empty_pages_count = 0
    last_cursor = None

    # Use the cursor-based incremental exports API
    base_url = f"{ZENDESK_API_URL}/api/v2/incremental/tickets/cursor.json"

    # Set initial params based on whether we have a cursor or not
    if cursor:
        logger.info(f"Using saved cursor: {cursor}")
        params = {"cursor": cursor, "include": "comment_count"}
    else:
        logger.info(f"Starting new extraction from timestamp: {start_timestamp}")
        params = {
            "start_time": start_timestamp,
            "include": "comment_count",  # Keep minimal to reduce payload size
        }

    next_page = True
    page_count = 0

    # Process each page from the API
    while next_page:
        # For subsequent requests, replace start_time with cursor
        if page_count > 0 and last_cursor:
            # Reset params to only include the cursor for subsequent requests
            params = {"cursor": last_cursor, "include": "comment_count"}

        # Fetch a page of tickets
        try:
            response = requests.get(base_url, params=params, auth=auth, timeout=60)
            response.raise_for_status()
            data = response.json()

            # Log the page retrieval
            page_count += 1
            logger.info("Retrieved page %s of tickets", page_count)

            # Get tickets from the response
            tickets = data.get("tickets", [])

            # Get cursor for next page from the after_cursor property
            last_cursor = data.get("after_cursor")

            # Also log the after_url for debugging purposes
            after_url = data.get("after_url")
            if after_url:
                logger.debug("After URL: %s", after_url)

            # Use end_of_stream property to determine if we should continue paginating
            end_of_stream = data.get("end_of_stream", False)
            next_page = not end_of_stream

            # Log pagination status based on end_of_stream
            if end_of_stream:
                logger.info("Reached end of stream (end_of_stream=true)")
            else:
                logger.info("More pages available (end_of_stream=false)")

            # Filter by end timestamp if specified
            if end_timestamp:
                filtered_tickets = filter_items_by_timestamp(
                    tickets, end_timestamp, "updated_at"
                )
            else:
                filtered_tickets = tickets

        except Exception as e:
            logger.error("Error fetching tickets: %s", str(e))
            next_page = False
            continue

        # Check if we got any tickets after filtering
        if len(filtered_tickets) == 0:
            empty_pages_count += 1
            logger.info(
                "Retrieved 0 tickets (Page %s). Empty pages in a row: %s",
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
            ticket_ids.extend([ticket["id"] for ticket in filtered_tickets])
            accumulated_tickets.extend(filtered_tickets)

            logger.info(
                "Retrieved %s tickets (Page %s). Total accumulated: %s",
                len(filtered_tickets),
                page_count,
                len(accumulated_tickets),
            )

        # If we've accumulated enough tickets, process and upload them
        if len(accumulated_tickets) >= UPLOAD_THRESHOLD:
            logger.info(
                "Reached upload threshold of %s tickets. Processing and uploading batch.",
                UPLOAD_THRESHOLD,
            )

            # Process tickets directly since we already have the full ticket data
            df = process_tickets_direct(
                accumulated_tickets, get_custom_field_values(auth)
            )

            # Upload to Snowflake
            uploaded_count = upload_to_snowflake(
                logger, df, target_schema, target_table, loader_engine
            )

            # Update metrics
            total_uploaded += uploaded_count
            logger.info(
                "Uploaded %s tickets. Total uploaded so far: %s",
                uploaded_count,
                total_uploaded,
            )

            # Clear accumulated tickets to free memory
            accumulated_tickets = []

        # Check if we're done based on end_of_stream
        if not next_page:
            logger.info("End of stream reached - no more pages to fetch")
            logger.info("Last cursor value (save for next export): %s", last_cursor)

        # Sleep between pages to avoid rate limiting
        time.sleep(1)

    # Process and upload any remaining tickets
    if accumulated_tickets:
        logger.info(
            "Processing and uploading final batch of %s tickets",
            len(accumulated_tickets),
        )

        # Process tickets
        df = process_tickets_direct(accumulated_tickets, get_custom_field_values(auth))

        # Upload to Snowflake
        uploaded_count = upload_to_snowflake(
            logger, df, target_schema, target_table, loader_engine
        )

        # Update metrics
        total_uploaded += uploaded_count
        logger.info(
            "Uploaded final batch of %s tickets. Total uploaded: %s",
            uploaded_count,
            total_uploaded,
        )

    # Return unique IDs and the last cursor for XCom
    unique_ids = list(set(ticket_ids))
    logger.info("Retrieved %s unique ticket IDs", len(unique_ids))
    logger.info("Total tickets uploaded to Snowflake: %s", total_uploaded)

    return {"ticket_ids": unique_ids, "last_cursor": last_cursor}


def process_tickets_direct(tickets, custom_field_values):
    """
    Process tickets directly from the incremental API response

    Args:
        tickets (list): List of ticket dictionaries
        custom_field_values (list): List of custom field values

    Returns:
        pd.DataFrame: Processed DataFrame
    """
    logger.info("Processing %s tickets from incremental API", len(tickets))

    if not tickets:
        logger.warning("No tickets data to process")
        return pd.DataFrame()

    # For large ticket volumes, process in chunks to avoid memory issues
    if len(tickets) > 10000:
        return process_tickets_in_chunks(tickets, custom_field_values)

    # Convert list of dictionaries to DataFrame
    df_tickets = pd.DataFrame(tickets)

    # Convert column names to uppercase
    df_tickets.columns = map(str.upper, df_tickets.columns)

    # Process tickets and extract fields
    return transform_tickets_dataframe(df_tickets, custom_field_values)


def process_tickets_in_chunks(tickets, custom_field_values):
    """
    Process tickets in chunks to avoid memory issues with large datasets

    Args:
        tickets (list): List of ticket dictionaries
        custom_field_values (list): List of custom field values

    Returns:
        pd.DataFrame: Processed DataFrame
    """
    logger.info("Processing %s tickets in chunks", len(tickets))
    chunk_size = 10000
    all_processed_dfs = []

    for i in range(0, len(tickets), chunk_size):
        chunk = tickets[i : i + chunk_size]
        logger.info(
            "Processing chunk %s/%s (%s tickets)",
            i // chunk_size + 1,
            (len(tickets) + chunk_size - 1) // chunk_size,
            len(chunk),
        )

        # Create DataFrame for this chunk
        df_chunk = pd.DataFrame(chunk)
        df_chunk.columns = map(str.upper, df_chunk.columns)

        # Process this chunk
        processed_chunk = transform_tickets_dataframe(df_chunk, custom_field_values)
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


def transform_tickets_dataframe(df_tickets, custom_field_values):
    """
    Transform a dataframe of tickets to match the expected Snowflake format

    Args:
        df_tickets (pd.DataFrame): DataFrame of tickets
        custom_field_values (list): List of custom field values

    Returns:
        pd.DataFrame: Transformed DataFrame
    """
    output_list = []

    logger.info("Transformation in progress...")
    for ind in df_tickets.index:
        # Extract all fields in the same order as TICKET_COLUMNS using dictionary comprehension
        # Use get() method to handle missing columns gracefully
        row_data = {
            column: df_tickets.get(column, pd.Series([None] * len(df_tickets)))[ind]
            for column in TICKET_COLUMNS
        }

        # Process custom fields
        custom_fields = row_data["CUSTOM_FIELDS"] or []
        custom_fields_out = []

        for key in custom_fields:
            if key.get("id") is None and key.get("value") is None:
                continue

            # Check if the value matches any of the custom field values we're interested in
            if key.get("value") in custom_field_values:
                custom_field_dict = {
                    "id": key.get("id"),
                    "value": key.get("value"),
                }
                custom_fields_out.append(custom_field_dict)

        # Ensure we have at least one custom field entry, even if empty
        if len(custom_fields_out) == 0:
            custom_fields_out = [{}]

        # Create the row list in the exact same order as defined in TICKET_COLUMNS
        # Override specific fields with custom values
        row_list = []
        for col in TICKET_COLUMNS:
            if col == "DESCRIPTION" or col == "SUBJECT":
                row_list.append(None)  # Always set these to None
            elif col == "CUSTOM_FIELDS":
                row_list.append(custom_fields_out)  # Use processed custom fields
            else:
                row_list.append(row_data[col])  # Use the value from row_data

        output_list.append(row_list)

    # Create output DataFrame with the columns defined in TICKET_COLUMNS
    output_df = pd.DataFrame(
        output_list,
        columns=TICKET_COLUMNS,
    )

    # Transform None to Null in dictionaries, matching the original implementation
    for index, row in output_df.iterrows():
        # Process SATISFACTION_RATING
        rating = row["SATISFACTION_RATING"]
        if isinstance(rating, dict):
            for key in rating:
                if rating[key] is None:
                    rating[key] = "null"
            output_df.at[index, "SATISFACTION_RATING"] = rating

        # Process VIA
        via = row["VIA"]
        if via is not None:
            via = str(via)
            via = via.replace("None", "'null'")
            output_df.at[index, "VIA"] = via

    logger.info("Processed %s tickets records", len(output_df))
    return output_df


def main():
    """
    Main function to orchestrate the ticket extraction and loading process
    This updated version:
    1. Uses cursor-based Incremental API for reliable ticket extraction
    2. Supports full refresh from a specific start date
    3. Automatically uses temporary table with swap for full refreshes
    4. Saves and retrieves cursor via Airflow XCom for efficient incremental extraction
    """
    logger.info("Starting Zendesk tickets extraction and loading")

    # Parse command line arguments
    args = parse_args()
    save_cursor = args.save_cursor.lower() == "true"
    use_saved_cursor = args.use_saved_cursor.lower() == "true"
    input_cursor = args.cursor if args.cursor else None

    # Log execution mode details
    if FULL_REFRESH:
        logger.info("Full refresh mode: TRUE (ignoring cursor)")
        if FULL_REFRESH_START_DATE:
            logger.info("Starting from custom date: %s", FULL_REFRESH_START_DATE)
        else:
            logger.info("Starting from default date: 2022-01-01")
        # In full refresh mode, don't use cursor
        use_saved_cursor = False
        input_cursor = None
    else:
        logger.info("Full refresh mode: FALSE (incremental mode)")
        if use_saved_cursor and input_cursor:
            logger.info("Using saved cursor: %s", input_cursor)
        else:
            logger.info("No cursor provided or not using saved cursor")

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
        "Extracting tickets updated between %s and %s", start_time_str, end_time_str
    )

    # Get ALL tickets using the cursor-based Incremental API
    # and load to target table
    result = get_incremental_tickets(
        start_time_str,
        end_time_str,
        start_timestamp,
        end_timestamp,
        auth,
        target_schema,
        target_table,
        loader_engine,
        cursor=input_cursor if use_saved_cursor else None,
    )

    ticket_ids = result.get("ticket_ids", [])
    last_cursor = result.get("last_cursor")

    if ticket_ids:
        logger.info(
            "Completed extraction with %s unique ticket IDs processed", len(ticket_ids)
        )
    else:
        logger.info("No ticket IDs found to process")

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

    logger.info("Zendesk tickets extraction and loading completed successfully")

    # Log the final cursor value
    if last_cursor:
        logger.info("Final cursor value: %s", last_cursor)

    # Return the result as JSON for Airflow XCom
    print(json.dumps({"ticket_ids_count": len(ticket_ids), "last_cursor": last_cursor}))

    # Return the full result dictionary for XCom
    return result


if __name__ == "__main__":
    result = main()
    # In Airflow KubernetesPodOperator, we need to ensure the output is properly serialized
    if isinstance(result, dict):
        print(json.dumps(result))
    sys.exit(0)
