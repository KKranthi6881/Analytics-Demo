"""
Script to extract tickets data from Zendesk API and load directly to Snowflake.
"""

import os
import sys
import time
from typing import Any, Dict, List, Optional, Tuple, Union

import pandas as pd
import requests
from zendesk_utils import (
    MAX_EMPTY_PAGES,
    SCHEMA_NAME,
    UPLOAD_THRESHOLD,
    create_auth,
    filter_items_by_timestamp,
    get_logger,
    get_time_filter,
    log_upload_summary,
    parse_args,
    setup_target_table,
    swap_tables,
    process_and_upload,
    upload_to_snowflake,
)

logger = get_logger("zendesk_tickets_extraction")

ZENDESK_API_URL = os.environ.get("ZENDESK_API_URL")
ZENDESK_API_EMAIL = os.environ.get("ZENDESK_API_EMAIL")
ZENDESK_API_TOKEN = os.environ.get("ZENDESK_API_TOKEN")
EXECUTION_DATE = os.environ.get("EXECUTION_DATE")
NEXT_EXECUTION_DATE = os.environ.get("NEXT_EXECUTION_DATE")
MAX_RETRIES = 3
# Check if we should do a full refresh
FULL_REFRESH = os.environ.get("FULL_REFRESH", "False").lower() in ("true", "1", "t")

# Get custom start date for full refresh (format: YYYY-MM-DD)
FULL_REFRESH_START_DATE = os.environ.get("FULL_REFRESH_START_DATE")

config_dict = os.environ.copy()

TABLE_NAME = "tickets"
TEMP_TABLE_NAME = f"{TABLE_NAME}_temp"
CHUNK_THRESHOLD = 10000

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


def get_custom_field_values(auth: Tuple[str, str]) -> List[str]:
    """
    Get custom field values for the Transaction issue type field

    Args:
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of custom field values
    """
    logger.info("Retrieving custom field values")
    custom_field_values: List[str] = []

    retry_count = 0
    success = False

    while not success and retry_count < MAX_RETRIES:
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

                logger.info(
                    "Retrieved %s custom field values", len(custom_field_values)
                )
            else:
                logger.info("No custom field options found for Transaction issue type")

            success = True

        except requests.exceptions.RequestException as request_error:
            retry_count += 1
            logger.warning(
                "Error fetching custom field values: %s. Retry %s/%s",
                str(request_error),
                retry_count,
                MAX_RETRIES,
            )

            if retry_count >= MAX_RETRIES:
                logger.warning(
                    "Max retries reached. Continuing without custom field values."
                )
                break

            # Sleep before retrying
            time.sleep(30)

    return custom_field_values


def fetch_tickets_page(
    page_url: str, params: Dict[str, Any], auth: Tuple[str, str], page_count: int
) -> Tuple[List[Dict[str, Any]], Optional[str], bool, bool]:
    """
    Fetch a single page of tickets with retry mechanism

    Args:
        page_url (str): URL to fetch tickets from
        params (dict): Query parameters
        auth (tuple): Authentication tuple (username, api_token)
        page_count (int): Current page count for logging

    Returns:
        tuple: (tickets, after_cursor, end_of_stream, success)
    """
    retry_count = 0
    success = False

    while not success and retry_count < MAX_RETRIES:
        try:
            logger.info("Fetching page %s of tickets", page_count)
            response = requests.get(page_url, params=params, auth=auth, timeout=60)
            response.raise_for_status()
            data = response.json()

            tickets = data.get("tickets", [])
            last_cursor = data.get("after_cursor")
            after_url = data.get("after_url")
            end_of_stream = data.get("end_of_stream", False)

            if after_url:
                logger.debug("After URL: %s", after_url)

            if end_of_stream:
                logger.info("Reached end of stream (end_of_stream=true)")
            else:
                logger.info("More pages available (end_of_stream=false)")

            logger.info("Retrieved %s tickets (Page %s)", len(tickets), page_count)
            return tickets, last_cursor, end_of_stream, True

        except Exception as e:
            retry_count += 1
            logger.warning(
                "Error fetching tickets page %s: %s. Retry %s/%s",
                page_count,
                str(e),
                retry_count,
                MAX_RETRIES,
            )

            if retry_count >= MAX_RETRIES:
                logger.error("Max retries reached. Moving on.")
                return [], None, True, False

            # Sleep before retrying
            time.sleep(30)

    return [], None, True, False


def get_incremental_tickets(
    start_timestamp: int,
    end_timestamp: Optional[int],
    auth: Tuple[str, str],
    target_schema: str,
    target_table: str,
    loader_engine: Any,
    cursor: Optional[str] = None,
) -> Dict[str, Union[str, None]]:
    """
    Get ALL tickets updated within a specific time range using cursor-based incremental exports

    Args:
        start_timestamp (int): Start time as Unix timestamp
        end_timestamp (int, optional): End time as Unix timestamp
        auth (tuple): Authentication tuple (username, api_token)
        target_schema (str): Target schema name
        target_table (str): Target table name
        loader_engine: Snowflake engine
        cursor (str, optional): Cursor from previous extraction to resume from

    Returns:
        dict: Dictionary containing list of ticket IDs and the last cursor value
    """

    ticket_ids: List[int] = []
    accumulated_tickets: List[Dict[str, Any]] = []
    total_uploaded: int = 0
    empty_pages_count: int = 0
    last_cursor: Optional[str] = None
    base_url = f"{ZENDESK_API_URL}/api/v2/incremental/tickets/cursor.json"

    if cursor:
        logger.info(f"Using saved cursor: {cursor}")
        params = {"cursor": cursor, "include": "comment_count"}
    else:
        logger.info(f"Starting new extraction from timestamp: {start_timestamp}")
        params = {
            "start_time": str(start_timestamp),
            "include": "comment_count",
        }

    next_page: bool = True
    page_count: int = 0

    while next_page:
        if page_count > 0 and last_cursor:
            params = {"cursor": last_cursor, "include": "comment_count"}

        # Use the new fetch_tickets_page function with retry logic
        tickets, last_cursor, end_of_stream, success = fetch_tickets_page(
            base_url, params, auth, page_count + 1
        )

        page_count += 1

        if not success:
            logger.error(
                "Failed to fetch tickets page after retries. Moving to next page."
            )
            if not last_cursor:
                next_page = False
                continue

        next_page = not end_of_stream

        if end_timestamp:
            filtered_tickets = filter_items_by_timestamp(
                tickets, end_timestamp, "updated_at"
            )
        else:
            filtered_tickets = tickets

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
            total_uploaded = process_and_upload(
                logger,
                accumulated_tickets,
                process_tickets_direct,
                (get_custom_field_values(auth),),
                target_schema,
                target_table,
                loader_engine,
                total_uploaded,
            )

            accumulated_tickets = []

        if not next_page:
            logger.info("End of stream reached - no more pages to fetch")
            logger.info("Last cursor value (save for next export): %s", last_cursor)

    if accumulated_tickets:
        logger.info(
            "Processing and uploading final batch of %s tickets",
            len(accumulated_tickets),
        )

        total_uploaded = process_and_upload(
            logger,
            accumulated_tickets,
            process_tickets_direct,
            (get_custom_field_values(auth),),
            target_schema,
            target_table,
            loader_engine,
            total_uploaded,
        )

    logger.info("Total tickets uploaded to Snowflake: %s", total_uploaded)

    return {"ticket_ids": str(total_uploaded), "last_cursor": last_cursor}


def process_tickets_direct(
    tickets: List[Dict[str, Any]], custom_field_values: List[str]
) -> pd.DataFrame:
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
    if len(tickets) > CHUNK_THRESHOLD:
        return process_tickets_in_chunks(tickets, custom_field_values)

    # Convert list of dictionaries to DataFrame
    df_tickets = pd.DataFrame(tickets)

    # Convert column names to uppercase
    df_tickets.columns = map(str.upper, df_tickets.columns)

    return transform_tickets_dataframe(df_tickets, custom_field_values)


def process_tickets_in_chunks(
    tickets: List[Dict[str, Any]], custom_field_values: List[str]
) -> pd.DataFrame:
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
    all_processed_dfs: List[pd.DataFrame] = []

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


def transform_tickets_dataframe(
    df_tickets: pd.DataFrame, custom_field_values: List[str]
) -> pd.DataFrame:
    """
    Transform a dataframe of tickets to match the expected Snowflake format

    Args:
        df_tickets (pd.DataFrame): DataFrame of tickets
        custom_field_values (list): List of custom field values

    Returns:
        pd.DataFrame: Transformed DataFrame
    """
    output_list: List[List[Any]] = []

    logger.info("Transformation in progress...")
    for df_index in df_tickets.index:
        # Extract all fields in the same order as TICKET_COLUMNS using dictionary comprehension
        # Use get() method to handle missing columns gracefully
        row_data = {
            column: df_tickets.get(column, pd.Series([None] * len(df_tickets)))[
                df_index
            ]
            for column in TICKET_COLUMNS
        }

        # Process custom fields
        custom_fields = row_data["CUSTOM_FIELDS"] or []
        custom_fields_out: List[Dict[str, Any]] = []

        for key in custom_fields:
            if key.get("id") is None and key.get("value") is None:
                continue

            if key.get("value") in custom_field_values:
                custom_field_dict = {
                    "id": key.get("id"),
                    "value": key.get("value"),
                }
                custom_fields_out.append(custom_field_dict)

        if len(custom_fields_out) == 0:
            custom_fields_out = [{}]

        # Create the row list in the exact same order as defined in TICKET_COLUMNS
        row_list: List[Any] = []
        for col in TICKET_COLUMNS:
            if col == "DESCRIPTION" or col == "SUBJECT":
                row_list.append(None)
            elif col == "CUSTOM_FIELDS":
                row_list.append(custom_fields_out)
            else:
                row_list.append(row_data[col])

        output_list.append(row_list)

    output_df = pd.DataFrame(
        output_list,
        columns=TICKET_COLUMNS,
    )

    for index, row in output_df.iterrows():
        rating = row["SATISFACTION_RATING"]
        if isinstance(rating, dict):
            for key in rating:
                if rating[key] is None:
                    rating[key] = "null"
            output_df.at[index, "SATISFACTION_RATING"] = rating

        via = row["VIA"]
        if via is not None:
            via = str(via)
            via = via.replace("None", "'null'")
            output_df.at[index, "VIA"] = via

    logger.info("Processed %s tickets records", len(output_df))
    return output_df


def main() -> Dict[str, Any]:
    """
    Main function

    Returns:
        Dict[str, Any]: Dictionary with extraction results
    """
    logger.info("Starting Zendesk tickets extraction and loading")

    args = parse_args()
    use_saved_cursor = args.use_saved_cursor.lower() == "true"
    input_cursor = args.cursor if args.cursor else None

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
    start_timestamp, end_timestamp = get_time_filter(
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

    result = get_incremental_tickets(
        start_timestamp,
        end_timestamp,
        auth,
        target_schema,
        target_table,
        loader_engine,
        cursor=input_cursor if use_saved_cursor else None,
    )

    last_cursor = result.get("last_cursor")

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

    if last_cursor:
        logger.info("Final cursor value: %s", last_cursor)

    return result


if __name__ == "__main__":
    result = main()
    sys.exit(0)
