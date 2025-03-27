"""
Utility functions for Zendesk API data extraction.
"""

import logging
import sys
import time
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

# Constants
MAX_RETRIES = 5
RETRY_WAIT_TIME = 60  # seconds to wait between retries
UPLOAD_THRESHOLD = (
    30000  # Number of records to accumulate before uploading to Snowflake
)
MAX_EMPTY_PAGES = 3  # Maximum number of consecutive empty pages before stopping
SCHEMA_NAME = "zendesk"


def get_logger(name):
    """
    Get a logger with the specified name

    Args:
        name (str): Name for the logger

    Returns:
        logging.Logger: Configured logger
    """
    return logging.getLogger(name)


def get_time_filter(
    logger, full_refresh, full_refresh_start_date, execution_date, next_execution_date
):
    """
    Create a time filter for the Zendesk API based on execution date and refresh mode
    Supports custom start date for full refresh

    Args:
        logger (logging.Logger): Logger to use
        full_refresh (bool): Whether to do a full refresh
        full_refresh_start_date (str): Custom start date for full refresh (format: YYYY-MM-DD)
        execution_date (str): Execution date from Airflow (format: YYYY-MM-DD)
        next_execution_date (str): Next execution date from Airflow (format: YYYY-MM-DD)

    Returns:
        tuple: (start_time_str, end_time_str, start_timestamp, end_timestamp)
    """
    # If full refresh, use the custom start date if provided, otherwise use default
    if full_refresh:
        if full_refresh_start_date:
            try:
                # Parse the custom start date
                start_time = datetime.strptime(full_refresh_start_date, "%Y-%m-%d")
                logger.info(
                    "Full refresh - retrieving data from custom date: %s",
                    full_refresh_start_date,
                )
            except ValueError:
                logger.warning(
                    "Invalid FULL_REFRESH_START_DATE format: %s. Expected YYYY-MM-DD. Using default start date.",
                    full_refresh_start_date,
                )
                # Default to beginning of 2022 if custom date is invalid
                start_time = datetime(2022, 1, 1)
                logger.info(
                    "Full refresh mode, retrieving data from date: %s",
                    start_time.strftime("%Y-%m-%d"),
                )
        else:
            # Default to beginning of 2022 if no custom date
            start_time = datetime(2022, 1, 1)
            logger.info(
                "Full refresh mode - retrieving data from default date: %s",
                start_time.strftime("%Y-%m-%d"),
            )

        end_time = datetime.utcnow()
    else:
        logger.info("Incremental refresh mode - retrieving only recent data")
        if not execution_date or not next_execution_date:
            # Default to last 24 hours if execution dates are not provided
            end_time = datetime.utcnow()
            start_time = end_time - timedelta(days=1)
        else:
            # Use Airflow execution dates
            start_time = datetime.strptime(execution_date, "%Y-%m-%d")
            end_time = datetime.strptime(next_execution_date, "%Y-%m-%d")

    # Convert to Unix timestamp for Incremental API
    start_timestamp = int(start_time.timestamp())
    end_timestamp = int(end_time.timestamp())

    # Also create string versions for logging
    start_time_str = start_time.strftime("%Y-%m-%dT%H:%M:%SZ")
    end_time_str = end_time.strftime("%Y-%m-%dT%H:%M:%SZ")

    return start_time_str, end_time_str, start_timestamp, end_timestamp


def create_auth(logger, api_email, api_token):
    """
    Create the authentication tuple for the Zendesk API

    Args:
        logger (logging.Logger): Logger to use
        api_email (str): Zendesk API email
        api_token (str): Zendesk API token

    Returns:
        tuple: (username, api_token)
    """
    if not api_email or not api_token:
        logger.error("Zendesk API credentials are not set")
        sys.exit(1)

    return (f"{api_email}/token", api_token)


def setup_target_table(
    logger, config_dict, schema_name, table_name, temp_table_name, full_refresh
):
    """
    Set up the target table based on refresh mode.
    If full refresh, create or truncate a temp table.
    If incremental, use the main table directly.

    Args:
        logger (logging.Logger): Logger to use
        config_dict (dict): Configuration dictionary
        schema_name (str): Schema name
        table_name (str): Table name
        temp_table_name (str): Temporary table name
        full_refresh (bool): Whether to do a full refresh

    Returns:
        tuple: (schema_name, table_name, loader_engine)
    """
    loader_engine = snowflake_engine_factory(config_dict, "LOADER")
    target_schema = schema_name

    if full_refresh:
        # For full refresh, always use temporary table
        target_table = temp_table_name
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
                    LIKE {target_schema}.{table_name}
                """
                )
    else:
        # For incremental refresh, use the main table directly
        target_table = table_name
        logger.info(
            "Incremental refresh mode: Using main table %s.%s",
            target_schema,
            target_table,
        )

    return target_schema, target_table, loader_engine


def log_upload_summary(logger, uploaded_count, total_uploaded):
    logger.info(
        "Uploaded final batch of %s tickets. Total uploaded: %s",
        uploaded_count,
        total_uploaded,
    )


def swap_tables(
    logger, loader_engine, schema_name, table_name, temp_table_name, full_refresh
):
    """
    Swap the temporary table with the main table

    Args:
        logger (logging.Logger): Logger to use
        loader_engine: Snowflake engine for executing SQL
        schema_name (str): Schema name
        table_name (str): Table name
        temp_table_name (str): Temporary table name
        full_refresh (bool): Whether to do a full refresh
    """
    if not full_refresh:
        # No need to swap for incremental updates
        return

    try:
        logger.info("Starting table swap: %s -> %s", temp_table_name, table_name)

        with loader_engine.connect() as connection:
            connection.execute(f"USE SCHEMA {schema_name}")
            # Begin transaction
            connection.execute("BEGIN")

            # Rename existing table to _old
            logger.info("Renaming %s to %s_old", table_name, table_name)
            connection.execute(
                f"""
                ALTER TABLE {schema_name}.{table_name} 
                RENAME TO {table_name}_old
            """
            )

            # Rename temp table to main table
            logger.info("Renaming %s to %s", temp_table_name, table_name)
            connection.execute(
                f"""
                ALTER TABLE {schema_name}.{temp_table_name}
                RENAME TO {table_name}
            """
            )

            # Drop old table
            logger.info("Dropping %s_old", table_name)
            connection.execute(
                f"""
                DROP TABLE {schema_name}.{table_name}_old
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


def upload_to_snowflake(logger, df, schema_name, table_name, loader_engine):
    """
    Upload processed data to Snowflake using the existing utilities

    Args:
        logger (logging.Logger): Logger to use
        df (pd.DataFrame): DataFrame to upload
        schema_name (str): Schema name
        table_name (str): Table name
        loader_engine: Snowflake engine

    Returns:
        int: Number of records uploaded, or 0 if no records were uploaded
    """
    if df.empty:
        logger.warning("No data to upload to Snowflake")
        return 0

    try:
        logger.info("Uploading %s records to %s.%s", len(df), schema_name, table_name)

        # For large dataframes, upload in chunks to avoid timeouts
        if len(df) > 10000:
            logger.info("Uploading %s records to Snowflake in chunks", len(df))
            chunk_size = 10000
            total_uploaded = 0

            for i in range(0, len(df), chunk_size):
                chunk = df.iloc[i : i + chunk_size]
                logger.info(
                    "Uploading chunk %s/%s (%s records)",
                    i // chunk_size + 1,
                    (len(df) + chunk_size - 1) // chunk_size,
                    len(chunk),
                )

                dataframe_uploader(
                    chunk,
                    loader_engine,
                    table_name=table_name,
                    schema=schema_name,
                    if_exists="append",
                    add_uploaded_at=True,
                )

                total_uploaded += len(chunk)
                logger.info("Completed uploading chunk %s", i // chunk_size + 1)

            logger.info(
                "Successfully uploaded %s records to %s.%s",
                total_uploaded,
                schema_name,
                table_name,
            )
            return total_uploaded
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

            logger.info(
                "Successfully uploaded %s records to %s.%s",
                len(df),
                schema_name,
                table_name,
            )
            return len(df)

    except Exception as upload_error:
        logger.error("Error uploading to Snowflake: %s", str(upload_error))
        return 0


def fetch_api_page(
    logger, next_page_url, base_url, params, auth, page_count, resource_name
):
    """
    Fetch a single page from the Zendesk API

    Args:
        logger (logging.Logger): Logger to use
        next_page_url (str): URL for the next page, if any
        base_url (str): Base URL for the API
        params (dict): Parameters for the API request
        auth (tuple): Authentication tuple
        page_count (int): Current page count
        resource_name (str): Name of the resource being fetched (for logging)

    Returns:
        tuple: (items, next_page_url, success)
    """
    logger.info("Retrieving page %s of %s", page_count, resource_name)
    retry_count = 0
    success = False
    items = []

    while not success and retry_count < MAX_RETRIES:
        try:
            # Use next_page_url if available, otherwise use base URL with params
            if next_page_url:
                response = requests.get(next_page_url, auth=auth)
            else:
                response = requests.get(base_url, params=params, auth=auth)

            response.raise_for_status()
            data = response.json()

            # Get items from the response - the key will be plural of resource_name (e.g. "tickets", "audits")
            key = (
                resource_name + "s"
                if not resource_name.endswith("s")
                else resource_name
            )
            items = data.get(key, [])
            next_page_url = data.get("next_page")

            success = True

        except requests.exceptions.RequestException as request_error:
            retry_count += 1
            logger.warning(
                "Error fetching %s: %s. Retry %s/%s",
                resource_name,
                str(request_error),
                retry_count,
                MAX_RETRIES,
            )

            if retry_count >= MAX_RETRIES:
                logger.error("Max retries reached. Moving on.")
                return [], None, False

            # Sleep before retrying
            time.sleep(RETRY_WAIT_TIME)

    return items, next_page_url, success


def filter_items_by_timestamp(items, end_timestamp, timestamp_field="created_at"):
    """
    Filter items by end timestamp

    Args:
        items (list): List of items
        end_timestamp (int): End timestamp
        timestamp_field (str): Name of the timestamp field (default: "created_at")

    Returns:
        list: Filtered items
    """
    filtered_items = []
    for item in items:
        timestamp_value = item.get(timestamp_field)
        if timestamp_value:
            timestamp_time = datetime.strptime(timestamp_value, "%Y-%m-%dT%H:%M:%SZ")
            item_timestamp = int(timestamp_time.timestamp())

            if item_timestamp <= end_timestamp:
                filtered_items.append(item)

    return filtered_items
