"""
Script to extract tickets data from Zendesk API and load directly to Snowflake.
Fixed to properly handle pagination limitations and upload in incremental batches of 30K records.
"""

import os
import sys
import json
import time
import logging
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
logger = logging.getLogger("zendesk_tickets_extraction")

# Get environment variables
ZENDESK_API_URL = os.environ.get("ZENDESK_API_URL")
ZENDESK_API_EMAIL = os.environ.get("ZENDESK_API_EMAIL")
ZENDESK_API_TOKEN = os.environ.get("ZENDESK_API_TOKEN")
EXECUTION_DATE = os.environ.get("EXECUTION_DATE")
NEXT_EXECUTION_DATE = os.environ.get("NEXT_EXECUTION_DATE")

# Check if we should do a full refresh
FULL_REFRESH = os.environ.get("FULL_REFRESH", "False").lower() in ("true", "1", "t")

# Environment configuration dictionary
config_dict = os.environ.copy()

# Constants
BATCH_SIZE = 1000  # Maximum supported by Zendesk API (don't change this)
MAX_RETRIES = 5
RETRY_WAIT_TIME = 60  # seconds to wait between retries
UPLOAD_THRESHOLD = (
    30000  # Number of records to accumulate before uploading to Snowflake
)


def get_time_filter():
    """
    Create a time filter for the Zendesk API based on execution date and refresh mode

    Returns:
        tuple: (start_time, end_time) in the format required by Zendesk API
    """
    # If full refresh, use a very old start date to get all tickets
    if FULL_REFRESH:
        logger.info("Full refresh mode enabled - retrieving all tickets")
        # Start from 2013,9,1 when zendesk was launched
        start_time = datetime(2013, 9, 1)
        end_time = datetime.utcnow()
    else:
        logger.info("Incremental refresh mode - retrieving only recent tickets")
        if not EXECUTION_DATE or not NEXT_EXECUTION_DATE:
            # Default to last 24 hours if execution dates are not provided
            end_time = datetime.utcnow()
            start_time = end_time - timedelta(days=1)
        else:
            # Use Airflow execution dates
            start_time = datetime.strptime(EXECUTION_DATE, "%Y-%m-%d")
            end_time = datetime.strptime(NEXT_EXECUTION_DATE, "%Y-%m-%d")

    # Format for Zendesk API: YYYY-MM-DDThh:mm:ssZ
    start_time_str = start_time.strftime("%Y-%m-%dT00:00:00Z")
    end_time_str = end_time.strftime("%Y-%m-%dT00:00:00Z")

    return start_time_str, end_time_str, start_time, end_time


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

            logger.info(f"Retrieved {len(custom_field_values)} custom field values")
        else:
            logger.info("No custom field options found for Transaction issue type")

    except requests.exceptions.RequestException as e:
        logger.warning(f"Error fetching custom field values: {str(e)}")
        logger.info("Continuing without custom field values")

    return custom_field_values


def get_all_ticket_ids(start_time, end_time, start_datetime, end_datetime, auth):
    """
    Get ALL ticket IDs updated within a specific time range using incremental API
    Modified to handle large numbers of tickets by using time slices when needed

    Args:
        start_time (str): Start time in Zendesk API format
        end_time (str): End time in Zendesk API format
        start_datetime (datetime): Start time as datetime object
        end_datetime (datetime): End time as datetime object
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of ticket IDs
    """
    logger.info(f"Retrieving ALL ticket IDs between {start_time} and {end_time}")

    # Break into small time slices to ensure complete data retrieval
    # This is more conservative but ensures we get ALL tickets
    return get_ticket_ids_with_time_slicing(start_datetime, end_datetime, auth)


def get_ticket_ids_with_time_slicing(start_datetime, end_datetime, auth):
    """
    Get ticket IDs by breaking the time period into smaller chunks
    This helps prevent timeouts and pagination issues for large date ranges

    Args:
        start_datetime (datetime): Start time as datetime object
        end_datetime (datetime): End time as datetime object
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of ticket IDs
    """
    all_ticket_ids = []

    # For each time chunk, use the search endpoint directly with timestamp-based conditions
    # This is more reliable than incremental API for large datasets

    # Break into 1-day chunks for better manageability and to overcome pagination issues
    chunk_size = timedelta(days=1)
    current_start = start_datetime

    chunk_number = 1
    total_chunks = ((end_datetime - start_datetime).days) + 1
    logger.info(
        f"Breaking retrieval into {total_chunks} daily chunks to ensure complete data"
    )

    while current_start < end_datetime:
        current_end = min(current_start + chunk_size, end_datetime)

        # Format dates for API
        start_str = current_start.strftime("%Y-%m-%dT00:00:00Z")
        end_str = current_end.strftime("%Y-%m-%dT00:00:00Z")

        logger.info(
            f"Processing chunk {chunk_number}/{total_chunks}: {start_str} to {end_str}"
        )

        # Get ticket IDs for this time slice using search API
        chunk_ids = get_ticket_ids_from_search(start_str, end_str, auth)
        all_ticket_ids.extend(chunk_ids)

        logger.info(
            f"Retrieved {len(chunk_ids)} ticket IDs for this day. Total IDs so far: {len(all_ticket_ids)}"
        )

        # Move to next chunk
        current_start = current_end
        chunk_number += 1

        # Short pause between chunks
        time.sleep(1)

    # Remove duplicates that might occur at chunk boundaries
    unique_ids = list(set(all_ticket_ids))
    logger.info(f"Retrieved {len(unique_ids)} unique ticket IDs across all time chunks")

    return unique_ids


def get_ticket_ids_from_search(start_time, end_time, auth):
    """
    Get ticket IDs using search API instead of incremental API to avoid pagination issues

    Args:
        start_time (str): Start time in Zendesk API format
        end_time (str): End time in Zendesk API format
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of ticket IDs
    """
    ticket_ids = []
    base_url = f"{ZENDESK_API_URL}/api/v2/search.json"

    # Create query to get tickets updated in the specified time range
    query = f"type:ticket updated>={start_time} updated<{end_time}"

    # Initialize pagination with page-based pagination
    page = 1
    page_size = 100  # Zendesk recommends 100 per page for search API
    has_more = True

    while has_more:
        retry_count = 0
        success = False

        while not success and retry_count < MAX_RETRIES:
            try:
                logger.info(
                    f"Requesting ticket search page {page} for {start_time} to {end_time}"
                )

                params = {"query": query, "page": page, "per_page": page_size}

                response = requests.get(
                    base_url,
                    params=params,
                    auth=auth,
                    headers={"Content-Type": "application/json"},
                )

                response.raise_for_status()
                data = response.json()
                results = data.get("results", [])

                if results:
                    # Extract ticket IDs
                    ids = [ticket["id"] for ticket in results]
                    ticket_ids.extend(ids)
                    logger.info(f"Retrieved {len(ids)} ticket IDs from page {page}")

                    # Check if we've received fewer results than requested (last page)
                    if len(results) < page_size:
                        has_more = False
                        logger.info("Reached last page of search results")
                    else:
                        # Move to next page
                        page += 1
                else:
                    # No more results
                    has_more = False
                    logger.info("No results found for this time period")

                success = True

            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(
                    f"Error searching for tickets: {str(e)}. Retry {retry_count}/{MAX_RETRIES}"
                )

                if retry_count >= MAX_RETRIES:
                    logger.error(
                        "Max retries reached for search. Moving to next time period."
                    )
                    has_more = False
                    break

                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)

        # Sleep between pages to avoid rate limiting
        time.sleep(1)

    logger.info(f"Total ticket IDs retrieved for period: {len(ticket_ids)}")
    return ticket_ids


def extract_and_process_tickets(ticket_ids, auth, custom_field_values):
    """
    Extract tickets from Zendesk API with incremental uploads to Snowflake

    Extracts, processes, and uploads tickets in batches of UPLOAD_THRESHOLD size

    Args:
        ticket_ids (list): List of ticket IDs
        auth (tuple): Authentication tuple (username, api_token)
        custom_field_values (list): List of custom field values for Transaction issue type

    Returns:
        int: Total number of tickets uploaded
    """
    total_uploaded = 0
    accumulated_tickets = []

    # For full refresh, truncate the table before starting
    if FULL_REFRESH:
        logger.info("Full refresh mode: truncating existing ticket data")
        loader_engine = snowflake_engine_factory(config_dict, "LOADER")
        with loader_engine.connect() as connection:
            connection.execute("TRUNCATE TABLE tap_zendesk.tickets")

    # Process tickets in manageable chunks
    batch_size = 5000  # Size of major chunks for processing
    for i in range(0, len(ticket_ids), batch_size):
        chunk = ticket_ids[i : i + batch_size]
        batch_num = i // batch_size + 1
        total_batches = (len(ticket_ids) + batch_size - 1) // batch_size

        logger.info(
            f"Processing major chunk {batch_num}/{total_batches} ({len(chunk)} tickets)"
        )

        # Extract tickets for this chunk
        chunk_tickets = extract_tickets_batch(chunk, auth)
        accumulated_tickets.extend(chunk_tickets)

        logger.info(
            f"Retrieved {len(chunk_tickets)} tickets in chunk {batch_num}. Total accumulated: {len(accumulated_tickets)}"
        )

        # If we've accumulated enough tickets, process and upload them
        if len(accumulated_tickets) >= UPLOAD_THRESHOLD:
            logger.info(
                f"Reached upload threshold of {UPLOAD_THRESHOLD} tickets. Processing and uploading batch."
            )

            # Process tickets
            df = process_tickets(accumulated_tickets, custom_field_values)

            # Upload to Snowflake
            upload_to_snowflake(df)

            # Update metrics
            total_uploaded += len(accumulated_tickets)
            logger.info(
                f"Uploaded {len(accumulated_tickets)} tickets. Total uploaded so far: {total_uploaded}"
            )

            # Clear accumulated tickets to free memory
            accumulated_tickets = []

        # Sleep between major chunks to avoid rate limits
        time.sleep(5)

    # Process and upload any remaining tickets
    if accumulated_tickets:
        logger.info(
            f"Processing and uploading final batch of {len(accumulated_tickets)} tickets"
        )

        # Process tickets
        df = process_tickets(accumulated_tickets, custom_field_values)

        # Upload to Snowflake
        upload_to_snowflake(df)

        # Update metrics
        total_uploaded += len(accumulated_tickets)

    logger.info(f"Total tickets uploaded to Snowflake: {total_uploaded}")
    return total_uploaded


def extract_tickets_batch(ticket_ids, auth):
    """
    Extract tickets from Zendesk API for a batch of ticket IDs

    Args:
        ticket_ids (list): List of ticket IDs
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of ticket dictionaries
    """
    tickets = []

    # Process tickets in batches to avoid rate limiting
    # Zendesk show_many endpoint has a limit of 100 IDs per request
    batch_size = 100  # This is the maximum Zendesk allows for show_many
    total_batches = (len(ticket_ids) + batch_size - 1) // batch_size

    for i in range(0, len(ticket_ids), batch_size):
        batch = ticket_ids[i : i + batch_size]
        batch_num = i // batch_size + 1

        logger.info(
            f"Processing batch {batch_num}/{total_batches} (tickets {i+1}-{min(i+batch_size, len(ticket_ids))})"
        )

        retry_count = 0
        success = False

        while not success and retry_count < MAX_RETRIES:
            try:
                # Use show_many endpoint to get multiple tickets at once
                comma_separated_ids = ",".join(map(str, batch))
                url = f"{ZENDESK_API_URL}/api/v2/tickets/show_many.json?ids={comma_separated_ids}"

                response = requests.get(
                    url, auth=auth, headers={"Content-Type": "application/json"}
                )

                response.raise_for_status()
                data = response.json()
                batch_tickets = data.get("tickets", [])

                if batch_tickets:
                    tickets.extend(batch_tickets)
                    logger.info(
                        f"Retrieved {len(batch_tickets)} tickets in batch {batch_num}"
                    )
                else:
                    logger.warning(f"No tickets returned for batch {batch_num}")

                success = True

            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(
                    f"Error fetching tickets batch {batch_num}: {str(e)}. Retry {retry_count}/{MAX_RETRIES}"
                )

                if retry_count >= MAX_RETRIES:
                    logger.error(
                        f"Max retries reached for batch {batch_num}. Skipping."
                    )
                    break

                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)

        # Sleep between batches to avoid rate limiting
        time.sleep(1)

    return tickets


def process_tickets(tickets, custom_field_values):
    """
    Process tickets data for loading to Snowflake

    Args:
        tickets (list): List of ticket dictionaries
        custom_field_values (list): List of custom field values for Transaction issue type

    Returns:
        pd.DataFrame: Processed DataFrame ready for Snowflake
    """
    logger.info("Processing tickets data")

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
    logger.info(f"Processing {len(tickets)} tickets in chunks")
    chunk_size = 5000
    all_processed_dfs = []

    for i in range(0, len(tickets), chunk_size):
        chunk = tickets[i : i + chunk_size]
        logger.info(
            f"Processing chunk {i//chunk_size + 1}/{(len(tickets) + chunk_size - 1)//chunk_size} ({len(chunk)} tickets)"
        )

        # Create DataFrame for this chunk
        df_chunk = pd.DataFrame(chunk)
        df_chunk.columns = map(str.upper, df_chunk.columns)

        # Process this chunk
        processed_chunk = transform_tickets_dataframe(df_chunk, custom_field_values)
        all_processed_dfs.append(processed_chunk)

        logger.info(f"Completed processing chunk {i//chunk_size + 1}")

    # Combine all processed chunks
    if all_processed_dfs:
        result_df = pd.concat(all_processed_dfs, ignore_index=True)
        logger.info(
            f"Combined {len(all_processed_dfs)} chunks into final dataframe of {len(result_df)} records"
        )
        return result_df
    else:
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
        CUSTOM_FIELDS = row_data["CUSTOM_FIELDS"] or []
        CUSTOM_FIELDS_OUT = []

        for key in CUSTOM_FIELDS:
            if key.get("id") is None and key.get("value") is None:
                continue
            else:
                # Check if the value matches any of the custom field values we're interested in
                if key.get("value") in custom_field_values:
                    CUSTOM_FIELDS_DICT_REC = {
                        "id": key.get("id"),
                        "value": key.get("value"),
                    }
                    CUSTOM_FIELDS_OUT.append(CUSTOM_FIELDS_DICT_REC)

        # Ensure we have at least one custom field entry, even if empty
        if len(CUSTOM_FIELDS_OUT) == 0:
            CUSTOM_FIELDS_OUT = [{}]

        # Create the row list in the exact same order as the original implementation
        row_list = [
            row_data["ALLOW_ATTACHMENTS"],
            row_data["ALLOW_CHANNELBACK"],
            row_data["ASSIGNEE_ID"],
            row_data["BRAND_ID"],
            row_data["COLLABORATOR_IDS"],
            row_data["CREATED_AT"],
            CUSTOM_FIELDS_OUT,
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

    logger.info(f"Processed {len(output_df)} tickets records")
    return output_df


def upload_to_snowflake(df):
    """
    Upload processed data to Snowflake using the existing utilities

    Args:
        df (pd.DataFrame): DataFrame to upload
    """
    if df.empty:
        logger.warning("No data to upload to Snowflake")
        return

    try:
        logger.info(f"Uploading {len(df)} records to Snowflake")

        # Create Snowflake engine using existing utility
        loader_engine = snowflake_engine_factory(config_dict, "LOADER")

        # For large dataframes, upload in chunks to avoid timeouts
        if len(df) > 10000:
            logger.info(f"Uploading {len(df)} records to Snowflake in chunks")
            chunk_size = 10000
            for i in range(0, len(df), chunk_size):
                chunk = df.iloc[i : i + chunk_size]
                logger.info(
                    f"Uploading chunk {i//chunk_size + 1}/{(len(df) + chunk_size - 1)//chunk_size} ({len(chunk)} records)"
                )

                dataframe_uploader(
                    chunk,
                    loader_engine,
                    table_name="tickets",
                    schema="tap_zendesk",
                    if_exists="append",
                    add_uploaded_at=True,
                )

                logger.info(f"Completed uploading chunk {i//chunk_size + 1}")
        else:
            # Upload data to Snowflake using existing utility
            dataframe_uploader(
                df,
                loader_engine,
                table_name="tickets",
                schema="tap_zendesk",
                if_exists="append",
                add_uploaded_at=True,
            )

        logger.info("Successfully uploaded tickets data to Snowflake")

    except Exception as e:
        logger.error(f"Error uploading to Snowflake: {str(e)}")
        sys.exit(1)


def main():
    """
    Main function to orchestrate the ticket extraction and loading process
    Optimized for handling large volumes of tickets (450k+) with incremental uploads
    """
    logger.info("Starting Zendesk tickets extraction and loading")
    logger.info(f"Full refresh mode: {FULL_REFRESH}")

    # Get time filter for the API query
    start_time, end_time, start_datetime, end_datetime = get_time_filter()

    # Create authentication for API calls
    auth = create_auth()

    # Get custom field values for Transaction issue type
    custom_field_values = get_custom_field_values(auth)

    logger.info(f"Extracting tickets updated between {start_time} and {end_time}")

    # Get ALL ticket IDs with improved method for large volumes
    ticket_ids = get_all_ticket_ids(
        start_time, end_time, start_datetime, end_datetime, auth
    )

    if ticket_ids:
        logger.info(f"Found {len(ticket_ids)} tickets to process")

        # Extract, process and upload in batches of UPLOAD_THRESHOLD
        total_uploaded = extract_and_process_tickets(
            ticket_ids, auth, custom_field_values
        )

        logger.info(f"Total tickets processed and uploaded: {total_uploaded}")
    else:
        logger.info("No ticket IDs found to process")

    logger.info("Zendesk tickets extraction and loading completed successfully")


if __name__ == "__main__":
    main()
