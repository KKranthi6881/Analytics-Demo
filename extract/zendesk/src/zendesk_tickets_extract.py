"""
Extract tickets data from Zendesk API
Supports both incremental and full refresh modes.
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
BATCH_SIZE = 100  # Number of tickets per API request
MAX_RETRIES = 5
RETRY_WAIT_TIME = 60  # seconds to wait between retries


def get_time_filter():
    """
    Create a time filter for the Zendesk API based on execution date and refresh mode

    Returns:
        tuple: (start_time, end_time) in the format required by Zendesk API
    """
    # If full refresh, use a very old start date to get all tickets
    if FULL_REFRESH:
        logger.info("Full refresh mode enabled - retrieving all tickets")
        # Start from 5 years ago (adjust as needed for your data volume)
        # set start date to 2013,01,01
        start_time = datetime(2013, 1, 1)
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

    return start_time_str, end_time_str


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


def extract_tickets(start_time, end_time, auth):
    """
    Extract tickets from Zendesk API

    Args:
        start_time (str): Start time in Zendesk API format
        end_time (str): End time in Zendesk API format
        auth (tuple): Authentication tuple (username, api_token)

    Returns:
        list: List of ticket dictionaries
    """
    all_tickets = []
    base_url = f"{ZENDESK_API_URL}/api/v2/search.json"

    # Create query to get tickets updated in the specified time range
    query = f"type:ticket updated>={start_time} updated<{end_time}"

    # Initialize pagination
    params = {
        "query": query,
        "per_page": BATCH_SIZE,
        "sort_by": "updated_at",
        "sort_order": "asc",
    }

    next_page = True
    page_count = 0

    while next_page:
        retry_count = 0
        success = False

        while not success and retry_count < MAX_RETRIES:
            try:
                logger.info(
                    f"Requesting tickets page {page_count + 1} with params: {params}"
                )
                response = requests.get(
                    base_url,
                    params=params,
                    auth=auth,
                    headers={"Content-Type": "application/json"},
                )

                response.raise_for_status()
                success = True

            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(
                    f"Error fetching tickets: {str(e)}. Retry {retry_count}/{MAX_RETRIES}"
                )

                if retry_count >= MAX_RETRIES:
                    logger.error("Max retries reached. Exiting.")
                    sys.exit(1)

                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)

        data = response.json()
        tickets = data.get("results", [])

        if tickets:
            logger.info(f"Retrieved {len(tickets)} tickets")
            all_tickets.extend(tickets)
            page_count += 1

            # Check if there's a next page URL
            next_page_url = data.get("next_page")
            if next_page_url:
                # Extract cursor for next page
                params = {"per_page": BATCH_SIZE}
                if "cursor" in next_page_url:
                    # Extract cursor parameter
                    cursor = next_page_url.split("cursor=")[1].split("&")[0]
                    params["cursor"] = cursor
                    params["query"] = query
            else:
                next_page = False
        else:
            logger.info("No more tickets to retrieve")
            next_page = False

    logger.info(f"Total tickets retrieved: {len(all_tickets)}")
    return all_tickets


def process_tickets(tickets):
    """
    Process tickets data for loading to Snowflake

    Args:
        tickets (list): List of ticket dictionaries

    Returns:
        pd.DataFrame: Processed DataFrame ready for Snowflake
    """
    logger.info("Processing tickets data")

    # Convert list of dictionaries to DataFrame
    df = pd.DataFrame(tickets)

    # Make column names uppercase to match existing pattern
    df.columns = map(str.upper, df.columns)

    # Handle nested JSON fields
    for column in df.columns:
        # Convert list columns to JSON strings
        if df[column].apply(lambda x: isinstance(x, list)).any():
            df[column] = df[column].apply(
                lambda x: json.dumps(x) if isinstance(x, list) else x
            )

        # Convert dict columns to JSON strings
        if df[column].apply(lambda x: isinstance(x, dict)).any():
            df[column] = df[column].apply(
                lambda x: json.dumps(x) if isinstance(x, dict) else x
            )

    output_list_ticket_field = []

    # Process custom fields (keeping the format consistent with existing code)
    if "CUSTOM_FIELDS" in df.columns:
        for ind in df.index:
            CUSTOM_FIELD_OPTIONS = df["custom_field_options"][ind]
            # print(CUSTOM_FIELD_OPTIONS)
            id = df["id"][ind]
            if (
                type(CUSTOM_FIELD_OPTIONS) is not float
            ):  # When the data is null CUSTOM_FIELD_OPTIONS is a float
                for key in CUSTOM_FIELD_OPTIONS:
                    # print(key['value'])
                    if (
                        id == 360020421853
                    ):  # We are only bringing the values related to this id which is the Transaction issue type custom field id(more here https://dbt.gitlabdata.com/#!/model/model.gitlab_snowflake.zendesk_tickets_xf)
                        ticket_field_value = key["value"]
                        output_list_ticket_field.append(ticket_field_value)
            else:
                continue

    # Ensure sensitive fields are removed/redacted
    if "DESCRIPTION" in df.columns:
        df["DESCRIPTION"] = None

    if "SUBJECT" in df.columns:
        df["SUBJECT"] = None

    logger.info(f"Processed {len(df)} tickets records")
    return df


def upload_to_snowflake(df):
    """
    Upload processed data to Snowflake using the existing utilities

    Args:
        df (pd.DataFrame): DataFrame to upload
    """
    try:
        logger.info("Uploading tickets data to Snowflake")

        # Create Snowflake engine using existing utility
        loader_engine = snowflake_engine_factory(config_dict, "LOADER")

        # For full refresh, truncate the table first
        if FULL_REFRESH:
            # Using raw SQL execution to truncate the table
            logger.info("Full refresh mode: truncating existing ticket data")
            with loader_engine.connect() as connection:
                connection.execute("TRUNCATE TABLE tap_zendesk.tickets")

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
    """
    logger.info("Starting Zendesk tickets extraction and loading")
    logger.info(f"Full refresh mode: {FULL_REFRESH}")

    # Get time filter for the API query
    start_time, end_time = get_time_filter()

    # Create authentication for API calls
    auth = create_auth()

    logger.info(f"Extracting tickets updated between {start_time} and {end_time}")

    # Extract tickets from Zendesk API
    tickets = extract_tickets(start_time, end_time, auth)

    if tickets:
        # Process the tickets data
        df = process_tickets(tickets)

        # Upload to Snowflake
        upload_to_snowflake(df)
    else:
        logger.info("No tickets to process")

    logger.info("Zendesk tickets extraction and loading completed successfully")


if __name__ == "__main__":
    main()
