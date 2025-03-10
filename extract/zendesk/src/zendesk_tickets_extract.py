"""
Script to extract tickets data from Zendesk API and load directly to Snowflake.
Includes proper cursor-based pagination for Zendesk API searches.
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
    handlers=[logging.StreamHandler(sys.stdout)]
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
    Extract tickets from Zendesk API with proper pagination handling
    
    Args:
        start_time (str): Start time in Zendesk API format
        end_time (str): End time in Zendesk API format
        auth (tuple): Authentication tuple (username, api_token)
    
    Returns:
        list: List of ticket dictionaries
    """
    all_tickets = []
    
    # Fixed approach for extracting tickets using proper cursor pagination
    # First get all ticket IDs in the given time range
    ticket_ids = get_ticket_ids(start_time, end_time, auth)
    
    if not ticket_ids:
        logger.info("No tickets found in the specified time range")
        return []
    
    # Then retrieve full ticket details for each ID
    logger.info(f"Retrieving full details for {len(ticket_ids)} tickets")
    
    # Process tickets in batches to avoid rate limiting
    batch_size = 25  # Smaller batch size for show_many endpoint
    for i in range(0, len(ticket_ids), batch_size):
        batch = ticket_ids[i:i+batch_size]
        batch_num = i // batch_size + 1
        total_batches = (len(ticket_ids) + batch_size - 1) // batch_size
        
        logger.info(f"Processing batch {batch_num}/{total_batches} (tickets {i+1}-{min(i+batch_size, len(ticket_ids))})")
        
        retry_count = 0
        success = False
        
        while not success and retry_count < MAX_RETRIES:
            try:
                # Use show_many endpoint to get multiple tickets at once
                comma_separated_ids = ",".join(map(str, batch))
                url = f"{ZENDESK_API_URL}/api/v2/tickets/show_many.json?ids={comma_separated_ids}"
                
                response = requests.get(
                    url,
                    auth=auth,
                    headers={"Content-Type": "application/json"}
                )
                
                response.raise_for_status()
                data = response.json()
                tickets = data.get("tickets", [])
                
                if tickets:
                    all_tickets.extend(tickets)
                    logger.info(f"Retrieved {len(tickets)} tickets in batch {batch_num}")
                
                success = True
                
            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(f"Error fetching tickets batch {batch_num}: {str(e)}. Retry {retry_count}/{MAX_RETRIES}")
                
                if retry_count >= MAX_RETRIES:
                    logger.error(f"Max retries reached for batch {batch_num}. Skipping.")
                    break
                
                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)
        
        # Sleep between batches to avoid rate limiting
        time.sleep(1)
    
    logger.info(f"Total tickets retrieved: {len(all_tickets)}")
    return all_tickets


def get_ticket_ids(start_time, end_time, auth):
    """
    Get ticket IDs updated within a specific time range using cursor pagination
    
    Args:
        start_time (str): Start time in Zendesk API format
        end_time (str): End time in Zendesk API format
        auth (tuple): Authentication tuple (username, api_token)
        
    Returns:
        list: List of ticket IDs
    """
    ticket_ids = []
    base_url = f"{ZENDESK_API_URL}/api/v2/incremental/tickets.json"
    
    # For incremental API, use start_time as Unix timestamp
    start_time_dt = datetime.strptime(start_time, "%Y-%m-%dT%H:%M:%SZ")
    unix_start_time = int(start_time_dt.timestamp())
    
    # Initialize request parameters
    params = {
        "start_time": unix_start_time,
        "per_page": BATCH_SIZE
    }
    
    has_more = True
    after_cursor = None
    page_count = 0
    
    # Use incremental API with cursor-based pagination
    while has_more:
        retry_count = 0
        success = False
        
        # If we have an after_cursor, use it
        if after_cursor:
            params["cursor"] = after_cursor
        
        while not success and retry_count < MAX_RETRIES:
            try:
                logger.info(f"Requesting ticket IDs page {page_count + 1} with params: {params}")
                
                response = requests.get(
                    base_url,
                    params=params,
                    auth=auth,
                    headers={"Content-Type": "application/json"}
                )
                
                response.raise_for_status()
                data = response.json()
                
                # Get tickets from response
                tickets = data.get("tickets", [])
                
                if tickets:
                    # Only keep tickets updated before end_time
                    end_time_dt = datetime.strptime(end_time, "%Y-%m-%dT%H:%M:%SZ")
                    
                    filtered_ids = []
                    for ticket in tickets:
                        updated_at = ticket.get("updated_at")
                        if updated_at:
                            # Parse the timestamp
                            updated_dt = datetime.strptime(updated_at, "%Y-%m-%dT%H:%M:%SZ")
                            if updated_dt <= end_time_dt:
                                filtered_ids.append(ticket["id"])
                    
                    ticket_ids.extend(filtered_ids)
                    logger.info(f"Retrieved {len(filtered_ids)} ticket IDs (page {page_count + 1})")
                
                # Check if we have more results
                after_cursor = data.get("after_cursor")
                has_more = data.get("end_of_stream", True) == False and after_cursor is not None
                
                if not has_more:
                    logger.info("Reached end of ticket stream")
                
                success = True
                page_count += 1
                
            except requests.exceptions.RequestException as e:
                retry_count += 1
                logger.warning(f"Error fetching ticket IDs: {str(e)}. Retry {retry_count}/{MAX_RETRIES}")
                
                if retry_count >= MAX_RETRIES:
                    logger.error("Max retries reached for ticket IDs. Exiting.")
                    sys.exit(1)
                
                # Sleep before retrying
                time.sleep(RETRY_WAIT_TIME)
        
        # Sleep between pages to avoid rate limiting
        time.sleep(1)
    
    logger.info(f"Total unique ticket IDs retrieved: {len(ticket_ids)}")
    return ticket_ids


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
    
    if df.empty:
        logger.warning("No tickets data to process")
        return df
    
    # Make column names uppercase to match existing pattern
    df.columns = map(str.upper, df.columns)
    
    # Handle nested JSON fields
    for column in df.columns:
        # Convert list columns to JSON strings
        if df[column].apply(lambda x: isinstance(x, list)).any():
            df[column] = df[column].apply(lambda x: json.dumps(x) if isinstance(x, list) else x)
        
        # Convert dict columns to JSON strings
        if df[column].apply(lambda x: isinstance(x, dict)).any():
            df[column] = df[column].apply(lambda x: json.dumps(x) if isinstance(x, dict) else x)
    
    output_list_ticket_field = []
    # Process custom fields (keeping the format consistent with existing code)
    if 'CUSTOM_FIELDS' in df.columns:
        # Process any specific custom fields if needed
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
    if 'DESCRIPTION' in df.columns:
        df['DESCRIPTION'] = None
    
    if 'SUBJECT' in df.columns:
        df['SUBJECT'] = None
    
    logger.info(f"Processed {len(df)} tickets records")
    return df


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
            add_uploaded_at=True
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
