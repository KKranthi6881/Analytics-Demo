"""
Script to extract tickets data from Zendesk API and load directly to Snowflake.
Uses the Incremental Export API for reliable ticket extraction.
Supports full refresh from a specific start date.
Automatically uses temporary table with final swap for full refreshes.
"""

import os
import sys
import time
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
SCHEMA_NAME = "tap_zendesk"
TABLE_NAME = "tickets"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"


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


def get_all_tickets(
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
    Get ALL tickets updated within a specific time range using incremental API
    Using efficient pagination approach instead of time chunking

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
        list: List of ticket IDs
    """
    logger.info(
        "Retrieving ALL tickets between %s and %s", start_time_str, end_time_str
    )

    ticket_ids = []
    accumulated_tickets = []
    total_uploaded = 0
    empty_pages_count = 0

    # Use the incremental API starting from start_timestamp
    base_url = f"{ZENDESK_API_URL}/api/v2/incremental/tickets.json"
    params = {
        "start_time": start_timestamp,
        "include": "comment_count",  # Keep minimal to reduce payload size
    }

    next_page = True
    next_page_url = None
    page_count = 0

    # Process each page from the API
    while next_page:
        # Fetch a page of tickets
        tickets, next_page_url, success = fetch_api_page(
            logger, next_page_url, base_url, params, auth, page_count + 1, "ticket"
        )

        if not success:
            next_page = False
            continue

        page_count += 1

        # Filter by end timestamp
        filtered_tickets = filter_items_by_timestamp(
            tickets, end_timestamp, "updated_at"
        )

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

        # Check if we're done
        if not next_page_url:
            next_page = False
            logger.info("No more pages to fetch")
        else:
            logger.info("Found next page URL")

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

    # Return unique IDs for reference
    unique_ids = list(set(ticket_ids))
    logger.info("Retrieved %s unique ticket IDs", len(unique_ids))
    logger.info("Total tickets uploaded to Snowflake: %s", total_uploaded)

    return unique_ids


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
    chunk_size = 5000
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
        # Extract all fields in the same order as the existing implementation
        # Use get() method to handle missing columns gracefully
        row_data = {
            "ALLOW_ATTACHMENTS": df_tickets.get(
                "ALLOW_ATTACHMENTS", pd.Series([None] * len(df_tickets))
            )[ind],
            "ALLOW_CHANNELBACK": df_tickets.get(
                "ALLOW_CHANNELBACK", pd.Series([None] * len(df_tickets))
            )[ind],
            "ASSIGNEE_ID": df_tickets.get(
                "ASSIGNEE_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "BRAND_ID": df_tickets.get("BRAND_ID", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "COLLABORATOR_IDS": df_tickets.get(
                "COLLABORATOR_IDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "CREATED_AT": df_tickets.get(
                "CREATED_AT", pd.Series([None] * len(df_tickets))
            )[ind],
            "CUSTOM_FIELDS": df_tickets.get(
                "CUSTOM_FIELDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "DESCRIPTION": df_tickets.get(
                "DESCRIPTION", pd.Series([None] * len(df_tickets))
            )[ind],
            "DUE_AT": df_tickets.get("DUE_AT", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "EMAIL_CC_IDS": df_tickets.get(
                "EMAIL_CC_IDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "EXTERNAL_ID": df_tickets.get(
                "EXTERNAL_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "FOLLOWER_IDS": df_tickets.get(
                "FOLLOWER_IDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "FOLLOWUP_IDS": df_tickets.get(
                "FOLLOWUP_IDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "FORUM_TOPIC_ID": df_tickets.get(
                "FORUM_TOPIC_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "GENERATED_TIMESTAMP": df_tickets.get(
                "GENERATED_TIMESTAMP", pd.Series([None] * len(df_tickets))
            )[ind],
            "GROUP_ID": df_tickets.get("GROUP_ID", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "HAS_INCIDENTS": df_tickets.get(
                "HAS_INCIDENTS", pd.Series([None] * len(df_tickets))
            )[ind],
            "ID": df_tickets.get("ID", pd.Series([None] * len(df_tickets)))[ind],
            "IS_PUBLIC": df_tickets.get(
                "IS_PUBLIC", pd.Series([None] * len(df_tickets))
            )[ind],
            "ORGANIZATION_ID": df_tickets.get(
                "ORGANIZATION_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "PRIORITY": df_tickets.get("PRIORITY", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "PROBLEM_ID": df_tickets.get(
                "PROBLEM_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "RECIPIENT": df_tickets.get(
                "RECIPIENT", pd.Series([None] * len(df_tickets))
            )[ind],
            "REQUESTER_ID": df_tickets.get(
                "REQUESTER_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "SATISFACTION_RATING": df_tickets.get(
                "SATISFACTION_RATING", pd.Series([None] * len(df_tickets))
            )[ind],
            "SHARING_AGREEMENT_IDS": df_tickets.get(
                "SHARING_AGREEMENT_IDS", pd.Series([None] * len(df_tickets))
            )[ind],
            "STATUS": df_tickets.get("STATUS", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "SUBJECT": df_tickets.get("SUBJECT", pd.Series([None] * len(df_tickets)))[
                ind
            ],
            "SUBMITTER_ID": df_tickets.get(
                "SUBMITTER_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "TAGS": df_tickets.get("TAGS", pd.Series([None] * len(df_tickets)))[ind],
            "TICKET_FORM_ID": df_tickets.get(
                "TICKET_FORM_ID", pd.Series([None] * len(df_tickets))
            )[ind],
            "TYPE": df_tickets.get("TYPE", pd.Series([None] * len(df_tickets)))[ind],
            "UPDATED_AT": df_tickets.get(
                "UPDATED_AT", pd.Series([None] * len(df_tickets))
            )[ind],
            "URL": df_tickets.get("URL", pd.Series([None] * len(df_tickets)))[ind],
            "VIA": df_tickets.get("VIA", pd.Series([None] * len(df_tickets)))[ind],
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

        # Create the row list in the exact same order as the original implementation
        row_list = [
            row_data["ALLOW_ATTACHMENTS"],
            row_data["ALLOW_CHANNELBACK"],
            row_data["ASSIGNEE_ID"],
            row_data["BRAND_ID"],
            row_data["COLLABORATOR_IDS"],
            row_data["CREATED_AT"],
            custom_fields_out,
            None,  # DESCRIPTION - explicitly set to None as in original
            row_data["DUE_AT"],
            row_data["EMAIL_CC_IDS"],
            row_data["EXTERNAL_ID"],
            row_data["FOLLOWER_IDS"],
            row_data["FOLLOWUP_IDS"],
            row_data["FORUM_TOPIC_ID"],
            row_data["GENERATED_TIMESTAMP"],
            row_data["GROUP_ID"],
            row_data["HAS_INCIDENTS"],
            row_data["ID"],
            row_data["IS_PUBLIC"],
            row_data["ORGANIZATION_ID"],
            row_data["PRIORITY"],
            row_data["PROBLEM_ID"],
            row_data["RECIPIENT"],
            row_data["REQUESTER_ID"],
            row_data["SATISFACTION_RATING"],
            row_data["SHARING_AGREEMENT_IDS"],
            row_data["STATUS"],
            None,  # SUBJECT - explicitly set to None as in original
            row_data["SUBMITTER_ID"],
            row_data["TAGS"],
            row_data["TICKET_FORM_ID"],
            row_data["TYPE"],
            row_data["UPDATED_AT"],
            row_data["URL"],
            row_data["VIA"],
        ]

        output_list.append(row_list)

    # Create output DataFrame with the exact same column names as original implementation
    output_df = pd.DataFrame(
        output_list,
        columns=[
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
        ],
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
    1. Uses Incremental API for reliable ticket extraction with improved pagination
    2. Supports full refresh from a specific start date
    3. Automatically uses temporary table with swap for full refreshes
    4. Stops after encountering multiple empty pages in a row
    """
    logger.info("Starting Zendesk tickets extraction and loading")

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
        "Extracting tickets updated between %s and %s", start_time_str, end_time_str
    )

    # Get ALL tickets using the Incremental API with improved pagination
    # and load to target table
    ticket_ids = get_all_tickets(
        start_time_str,
        end_time_str,
        start_timestamp,
        end_timestamp,
        auth,
        target_schema,
        target_table,
        loader_engine,
    )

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


if __name__ == "__main__":
    main()
