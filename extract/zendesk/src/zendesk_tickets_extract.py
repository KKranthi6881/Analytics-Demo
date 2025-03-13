"""
Script to extract tickets data from Zendesk API.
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

# Get custom start date for full refresh (format: YYYY-MM-DD)
# This allows running a full refresh from a specific date rather than from the beginning
FULL_REFRESH_START_DATE = os.environ.get("FULL_REFRESH_START_DATE")

# Environment configuration dictionary
config_dict = os.environ.copy()

# Constants
BATCH_SIZE = 100  # Maximum recommended for Zendesk API show_many endpoint
MAX_RETRIES = 5
RETRY_WAIT_TIME = 60  # seconds to wait between retries
UPLOAD_THRESHOLD = (
    30000  # Number of records to accumulate before uploading to Snowflake
)
SCHEMA_NAME = "tap_zendesk"
TABLE_NAME = "tickets"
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
                    f"Full refresh mode enabled - retrieving tickets from custom date: {FULL_REFRESH_START_DATE}"
                )
            except ValueError:
                logger.warning(
                    f"Invalid FULL_REFRESH_START_DATE format: {FULL_REFRESH_START_DATE}. Expected YYYY-MM-DD. Using default start date."
                )
                # Default to beginning of 2013 if custom date is invalid
                start_time = datetime(2013, 1, 1)
                logger.info(
                    f"Full refresh mode enabled - retrieving tickets from default date: {start_time.strftime('%Y-%m-%d')}"
                )
        else:
            # Default to beginning of 2013 if no custom date
            start_time = datetime(2013, 1, 1)
            logger.info(
                f"Full refresh mode enabled - retrieving tickets from default date: {start_time.strftime('%Y-%m-%d')}"
            )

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
            f"Full refresh mode: Using temporary table {target_schema}.{target_table}"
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
                    f"Truncating existing temporary table {target_schema}.{target_table}"
                )
                connection.execute(f"TRUNCATE TABLE {target_schema}.{target_table}")
            else:
                # Create temp table like the main table
                logger.info(f"Creating temporary table {target_schema}.{target_table}")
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
            f"Incremental refresh mode: Using main table {target_schema}.{target_table}"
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
        logger.info(f"Starting table swap: {TEMP_TABLE_NAME} -> {TABLE_NAME}")

        with loader_engine.connect() as connection:
            # Begin transaction
            connection.execute("BEGIN")

            # Rename existing table to _old
            logger.info(f"Renaming {TABLE_NAME} to {TABLE_NAME}_old")
            connection.execute(
                f"""
                ALTER TABLE {SCHEMA_NAME}.{TABLE_NAME} 
                RENAME TO {TABLE_NAME}_old
            """
            )

            # Rename temp table to main table
            logger.info(f"Renaming {TEMP_TABLE_NAME} to {TABLE_NAME}")
            connection.execute(
                f"""
                ALTER TABLE {SCHEMA_NAME}.{TEMP_TABLE_NAME}
                RENAME TO {TABLE_NAME}
            """
            )

            # Drop old table
            logger.info(f"Dropping {TABLE_NAME}_old")
            connection.execute(
                f"""
                DROP TABLE {SCHEMA_NAME}.{TABLE_NAME}_old
            """
            )

            # Commit transaction
            connection.execute("COMMIT")

            logger.info("Table swap completed successfully")
    except Exception as e:
        logger.error(f"Error during table swap: {str(e)}")

        # Try to rollback
        try:
            with loader_engine.connect() as connection:
                connection.execute("ROLLBACK")
                logger.info("Transaction rolled back")
        except Exception as rollback_error:
            logger.error(f"Error during rollback: {str(rollback_error)}")

        sys.exit(1)


def get_all_ticket_ids(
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
    Get ALL ticket IDs updated within a specific time range using incremental API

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
        f"Retrieving ALL ticket IDs between {start_time_str} and {end_time_str}"
    )

    # Use incremental API with appropriate parameters
    # The incremental API is more reliable for getting all updates
    ticket_ids = []

    # Process in manageable time chunks to avoid timeouts
    # This is especially important for very large date ranges
    chunk_duration = 30 * 24 * 60 * 60  # 30 days in seconds

    # Calculate the number of chunks needed
    time_range = end_timestamp - start_timestamp
    num_chunks = max(1, (time_range + chunk_duration - 1) // chunk_duration)

    logger.info(f"Breaking retrieval into {num_chunks} time chunks")

    accumulated_tickets = []
    total_uploaded = 0

    for chunk_index in range(num_chunks):
        chunk_start = start_timestamp + chunk_index * chunk_duration
        chunk_end = min(
            start_timestamp + (chunk_index + 1) * chunk_duration, end_timestamp
        )

        # Convert timestamps back to readable format for logging
        chunk_start_str = datetime.fromtimestamp(chunk_start).strftime(
            "%Y-%m-%d %H:%M:%S"
        )
        chunk_end_str = datetime.fromtimestamp(chunk_end).strftime("%Y-%m-%d %H:%M:%S")

        logger.info(
            f"Processing chunk {chunk_index+1}/{num_chunks}: {chunk_start_str} to {chunk_end_str}"
        )

        chunk_ids = get_ticket_ids_from_incremental(chunk_start, auth)

        # Filter by end timestamp (incremental API doesn't have end time parameter)
        filtered_tickets = []
        for ticket in chunk_ids["tickets"]:
            updated_at = ticket.get("updated_at")
            if updated_at:
                # Convert ISO format to timestamp
                updated_time = datetime.strptime(updated_at, "%Y-%m-%dT%H:%M:%SZ")
                updated_timestamp = int(updated_time.timestamp())

                if updated_timestamp <= chunk_end:
                    filtered_tickets.append(ticket)

        ticket_ids.extend([ticket["id"] for ticket in filtered_tickets])
        logger.info(
            f"Retrieved {len(filtered_tickets)} tickets for this time chunk. Total IDs so far: {len(ticket_ids)}"
        )

        # If we have enough tickets, process and upload a batch
        if filtered_tickets:
            accumulated_tickets.extend(filtered_tickets)

            # If we've accumulated enough tickets, process and upload them
            if len(accumulated_tickets) >= UPLOAD_THRESHOLD:
                logger.info(
                    f"Reached upload threshold of {UPLOAD_THRESHOLD} tickets. Processing and uploading batch."
                )

                # Process tickets directly since we already have the full ticket data
                df = process_tickets_direct(
                    accumulated_tickets, get_custom_field_values(auth)
                )

                # Upload to Snowflake
                upload_to_snowflake(df, target_schema, target_table, loader_engine)

                # Update metrics
                total_uploaded += len(accumulated_tickets)
                logger.info(
                    f"Uploaded {len(accumulated_tickets)} tickets. Total uploaded so far: {total_uploaded}"
                )

                # Clear accumulated tickets to free memory
                accumulated_tickets = []

        # Sleep between chunks to avoid rate limiting
        time.sleep(1)

    # Process and upload any remaining tickets
    if accumulated_tickets:
        logger.info(
            f"Processing and uploading final batch of {len(accumulated_tickets)} tickets"
        )

        # Process tickets
        df = process_tickets_direct(accumulated_tickets, get_custom_field_values(auth))

        # Upload to Snowflake
        upload_to_snowflake(df, target_schema, target_table, loader_engine)

        # Update metrics
        total_uploaded += len(accumulated_tickets)
        logger.info(
            f"Uploaded final batch of {len(accumulated_tickets)} tickets. Total uploaded: {total_uploaded}"
        )

    # Return unique IDs for reference
    unique_ids = list(set(ticket_ids))
    logger.info(f"Retrieved {len(unique_ids)} unique ticket IDs")
    logger.info(f"Total tickets uploaded to Snowflake: {total_uploaded}")

    return unique_ids


def get_ticket_ids_from_incremental(start_time, auth):
    """
    Get ticket IDs using the incremental API which reliably returns ALL updates

    Args:
        start_time (int): Start time as Unix timestamp
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        dict: Dictionary containing tickets and next_page URL
    """
    all_tickets = []
    base_url = f"{ZENDESK_API_URL}/api/v2/incremental/tickets.json"

    # Initialize with the start_time parameter
    params = {
        "start_time": start_time,
        "include": "comment_count",  # Keep minimal to reduce payload size
    }

    next_page = True
    next_page_url = None
    page_count = 0

    while next_page:
        retry_count = 0
        success = False

        while not success and retry_count < MAX_RETRIES:
            try:
                page_count += 1

                # Use next_page_url if available, otherwise use base URL with params
                if next_page_url:
                    response = requests.get(next_page_url, auth=auth)
                else:
                    response = requests.get(base_url, params=params, auth=auth)

                response.raise_for_status()
                data = response.json()

                # Get tickets from this page
                tickets = data.get("tickets", [])
                all_tickets.extend(tickets)
                logger.info(
                    f"Retrieved {len(tickets)} tickets from incremental API (page {page_count})"
                )

                # Check for the next_page URL
                next_page_url = data.get("next_page")
                if next_page_url:
                    logger.info(f"Found next page URL")
                else:
                    next_page = False
                    logger.info("No more pages to fetch")

                success = True

            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(
                    f"Error fetching incremental tickets: {str(e)}. Retry {retry_count}/{MAX_RETRIES}"
                )

                if retry_count >= MAX_RETRIES:
                    logger.error(
                        "Max retries reached for incremental API. Stopping pagination."
                    )
                    next_page = False
                    break

                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)

        # Sleep between pages to avoid rate limiting
        time.sleep(1)

    logger.info(f"Total tickets retrieved from incremental API: {len(all_tickets)}")
    return {"tickets": all_tickets, "next_page": next_page_url}


def process_tickets_direct(tickets, custom_field_values):
    """
    Process tickets directly from the incremental API response

    Args:
        tickets (list): List of ticket dictionaries
        custom_field_values (list): List of custom field values

    Returns:
        pd.DataFrame: Processed DataFrame
    """
    logger.info(f"Processing {len(tickets)} tickets from incremental API")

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


def upload_to_snowflake(df, schema_name, table_name, loader_engine):
    """
    Upload processed data to Snowflake using the existing utilities

    Args:
        df (pd.DataFrame): DataFrame to upload
        schema_name (str): Schema name
        table_name (str): Table name
        loader_engine: Snowflake engine
    """
    if df.empty:
        logger.warning("No data to upload to Snowflake")
        return

    try:
        logger.info(f"Uploading {len(df)} records to {schema_name}.{table_name}")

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
                    table_name=table_name,
                    schema=schema_name,
                    if_exists="append",
                    add_uploaded_at=True,
                )

                logger.info(f"Completed uploading chunk {i//chunk_size + 1}")
        else:
            # Upload data to Snowflake using existing utility
            dataframe_uploader(
                df,
                loader_engine,
                table_name=table_name,
                schema=schema_name,
                if_exists="append",
                add_uploaded_at=True,
            )

        logger.info(f"Successfully uploaded tickets data to {schema_name}.{table_name}")

    except Exception as e:
        logger.error(f"Error uploading to Snowflake: {str(e)}")
        sys.exit(1)


def main():
    """
    Main function to orchestrate the ticket extraction and loading process
    This updated version:
    1. Uses Incremental API for reliable ticket extraction
    2. Supports full refresh from a specific start date
    3. Automatically uses temporary table with swap for full refreshes
    """
    logger.info("Starting Zendesk tickets extraction and loading")

    # Log execution mode details
    if FULL_REFRESH:
        if FULL_REFRESH_START_DATE:
            logger.info(
                f"Full refresh mode: TRUE (from custom date: {FULL_REFRESH_START_DATE})"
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
        f"Extracting tickets updated between {start_time_str} and {end_time_str}"
    )

    # Get ALL ticket IDs using the Incremental API and load to target table
    ticket_ids = get_all_ticket_ids(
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
            f"Completed extraction with {len(ticket_ids)} unique ticket IDs processed"
        )
    else:
        logger.info("No ticket IDs found to process")

    # If full refresh, swap temp table with the main table
    if FULL_REFRESH:
        swap_tables(loader_engine)

    logger.info("Zendesk tickets extraction and loading completed successfully")


if __name__ == "__main__":
    main()
