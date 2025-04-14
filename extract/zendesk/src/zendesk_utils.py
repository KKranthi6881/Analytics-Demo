"""
Utility functions for Zendesk API data extraction.
"""

import argparse
import logging
import sys
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional, Tuple

import pandas as pd
from gitlabdata.orchestration_utils import dataframe_uploader, snowflake_engine_factory
from sqlalchemy import text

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


def get_logger(name: str) -> logging.Logger:
    """
    Get a logger with the specified name

    Args:
        name (str): Name for the logger

    Returns:
        logging.Logger: Configured logger
    """
    return logging.getLogger(name)


def parse_args() -> argparse.Namespace:
    """
    Parse command line arguments.

    Returns:
        argparse.Namespace: Parsed arguments
    """
    parser = argparse.ArgumentParser(
        description="Extract Zendesk ticket and ticket audits data"
    )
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


def get_time_filter(
    logger: logging.Logger,
    full_refresh: bool,
    full_refresh_start_date: Optional[str],
    execution_date: Optional[str],
    next_execution_date: Optional[str],
) -> Tuple[int, int]:
    """
    Create a time filter for the Zendesk API based on execution date and refresh mode
    Supports custom start date for full refresh

    Args:
        logger (logging.Logger): Logger to use
        full_refresh (bool): Whether to do a full refresh
        full_refresh_start_date (str, optional): Custom start date for full refresh (format: YYYY-MM-DD)
        execution_date (str, optional): Execution date from Airflow (format: YYYY-MM-DD)
        next_execution_date (str, optional): Next execution date from Airflow (format: YYYY-MM-DD)

    Returns:
        tuple: (start_timestamp, end_timestamp)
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
                    "Invalid FULL_REFRESH_START_DATE format: %s. Expected YYYY-MM-DD. Marking the task as failed.",
                    full_refresh_start_date,
                )
                sys.exit(1)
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

    # Also create string versions for logging (not returned, as return type is fixed to (int, int))
    start_time_str = start_time.strftime("%Y-%m-%dT%H:%M:%SZ")
    end_time_str = end_time.strftime("%Y-%m-%dT%H:%M:%SZ")

    return start_timestamp, end_timestamp


def create_auth(
    logger: logging.Logger, api_email: Optional[str], api_token: Optional[str]
) -> Tuple[str, str]:
    """
    Create the authentication tuple for the Zendesk API

    Args:
        logger (logging.Logger): Logger to use
        api_email (str, optional): Zendesk API email
        api_token (str, optional): Zendesk API token

    Returns:
        tuple: (username, api_token)
    """
    if not api_email or not api_token:
        logger.error("Zendesk API credentials are not set")
        sys.exit(1)

    return (f"{api_email}/token", api_token)


def setup_target_table(
    logger: logging.Logger,
    config_dict: Dict[str, str],
    schema_name: str,
    table_name: str,
    temp_table_name: str,
    full_refresh: bool,
) -> Tuple[str, str, Any]:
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

    # Use the original snowflake_engine_factory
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
            # Check if temp table exists - using text() to parameterize the query
            check_query = text(
                """
                SELECT COUNT(*)
                FROM INFORMATION_SCHEMA.TABLES
                WHERE TABLE_SCHEMA = :schema
                AND TABLE_NAME = :table
            """
            )

            result = connection.execute(
                check_query, {"schema": target_schema, "table": target_table}
            ).fetchone()

            if result[0] > 0:
                # Truncate existing temp table
                logger.info(
                    "Truncating existing temporary table %s.%s",
                    target_schema,
                    target_table,
                )

                # For Snowflake, we need to use fully qualified names
                # But we can't use bind parameters in identifiers directly
                # So we'll construct a safe query using text()
                truncate_query = f"TRUNCATE TABLE {target_schema}.{target_table}"
                connection.execute(text(truncate_query))
            else:
                # Create temp table like the main table
                logger.info(
                    "Creating temporary table %s.%s", target_schema, target_table
                )

                # Again, we need to use fully qualified names for Snowflake
                create_query = f"""
                    CREATE TABLE IF NOT EXISTS {target_schema}.{target_table}
                    LIKE {target_schema}.{table_name}
                """
                connection.execute(text(create_query))
    else:
        # For incremental refresh, use the main table directly
        target_table = table_name
        logger.info(
            "Incremental refresh mode: Using main table %s.%s",
            target_schema,
            target_table,
        )

    return target_schema, target_table, loader_engine


def log_upload_summary(
    logger: logging.Logger, uploaded_count: int, total_uploaded: int
) -> None:
    """
    Log a summary of the upload operation

    Args:
        logger (logging.Logger): Logger to use
        uploaded_count (int): Count of records uploaded in the last batch
        total_uploaded (int): Total count of records uploaded
    """
    logger.info(
        "Uploaded final batch of %s tickets. Total uploaded: %s",
        uploaded_count,
        total_uploaded,
    )


def swap_tables(
    logger: logging.Logger,
    loader_engine: Any,
    schema_name: str,
    table_name: str,
    temp_table_name: str,
    full_refresh: bool,
) -> None:
    """
    Swap the temporary table with the main table using safer SQL approaches

    Args:
        logger (logging.Logger): Logger to use
        loader_engine: Snowflake engine for executing SQL
        schema_name (str): Schema name
        table_name (str): Table name
        temp_table_name (str): Temporary table name
        full_refresh (bool): Whether to do a full refresh
    """
    from sqlalchemy import text

    if not full_refresh:
        # No need to swap for incremental updates
        return

    try:
        logger.info("Starting table swap: %s -> %s", temp_table_name, table_name)

        with loader_engine.connect() as connection:
            # Use schema
            use_schema_query = f"USE SCHEMA {schema_name}"
            connection.execute(text(use_schema_query))

            # Begin transaction
            connection.execute(text("BEGIN"))

            # Rename existing table to _old
            logger.info("Renaming %s to %s_old", table_name, table_name)
            old_table_name = f"{table_name}_old"

            # Snowflake requires fully qualified object names
            rename_old_query = f"""
                ALTER TABLE {schema_name}.{table_name} 
                RENAME TO {schema_name}.{old_table_name}
            """
            connection.execute(text(rename_old_query))

            # Rename temp table to main table
            logger.info("Renaming %s to %s", temp_table_name, table_name)
            rename_temp_query = f"""
                ALTER TABLE {schema_name}.{temp_table_name}
                RENAME TO {schema_name}.{table_name}
            """
            connection.execute(text(rename_temp_query))

            # Drop old table
            logger.info("Dropping %s_old", table_name)
            drop_query = f"DROP TABLE {schema_name}.{old_table_name}"
            connection.execute(text(drop_query))

            # Commit transaction
            connection.execute(text("COMMIT"))

            logger.info("Table swap completed successfully")

    except Exception as swap_error:
        logger.error("Error during table swap: %s", str(swap_error))

        # Try to rollback
        try:
            with loader_engine.connect() as connection:
                connection.execute(text("ROLLBACK"))
                logger.info("Transaction rolled back")
        except Exception as rollback_error:
            logger.error("Error during rollback: %s", str(rollback_error))

        sys.exit(1)


def upload_to_snowflake(
    logger: logging.Logger,
    df: pd.DataFrame,
    schema_name: str,
    table_name: str,
    loader_engine: Any,
) -> int:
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


def filter_items_by_timestamp(
    items: List[Dict[str, Any]],
    end_timestamp: int,
    timestamp_field: str = "created_at",
) -> List[Dict[str, Any]]:
    """
    Filter items by end timestamp

    Args:
        items (list): List of items
        end_timestamp (int): End timestamp
        timestamp_field (str): Name of the timestamp field (default: "created_at")

    Returns:
        list: Filtered items
    """
    filtered_items: List[Dict[str, Any]] = []
    for item in items:
        timestamp_value = item.get(timestamp_field)
        if timestamp_value:
            timestamp_time = datetime.strptime(timestamp_value, "%Y-%m-%dT%H:%M:%SZ")
            item_timestamp = int(timestamp_time.timestamp())

            if item_timestamp <= end_timestamp:
                filtered_items.append(item)

    return filtered_items


def process_and_upload_batch(
    logger,
    accumulated_items,
    process_function,
    process_args,
    target_schema,
    target_table,
    loader_engine,
    item_type="items",
):
    """
    Process and upload a batch of items to Snowflake

    Args:
        logger: Logger instance
        accumulated_items (list): List of items to process
        process_function (callable): Function to process the items
        target_schema (str): Target schema name
        target_table (str): Target table name
        loader_engine: Database engine for Snowflake
        item_type (str): Description of items for logging (e.g., "tickets", "audits")

    Returns:
        int: Number of records uploaded
    """
    if not accumulated_items:
        logger.info(f"No {item_type} to process and upload")
        return 0

    logger.info(
        f"Processing and uploading batch of {len(accumulated_items)} {item_type}"
    )
    df = process_function(accumulated_items)

    # Upload to Snowflake
    uploaded_count = upload_to_snowflake(
        logger, df, target_schema, target_table, loader_engine
    )

    logger.info(f"Uploaded {uploaded_count} {item_type} records to Snowflake")

    return uploaded_count


def process_and_upload(
    logger,
    accumulated_items,
    process_function,
    process_args,
    target_schema,
    target_table,
    loader_engine,
    total_uploaded,
):
    """
    Process and upload items, then update and log the total uploaded count.

    Args:
        logger: Logger instance
        accumulated_items: List of items to process
        process_function: Function to process the items
        process_args: Tuple of arguments to pass to the process function
        target_schema: Target schema name in Snowflake
        target_table: Target table name in Snowflake
        loader_engine: Snowflake engine
        total_uploaded: Current count of total uploaded items

    Returns:
        int: Updated count of total uploaded items
    """
    df = process_function(accumulated_items, *process_args)

    uploaded_count = upload_to_snowflake(
        logger, df, target_schema, target_table, loader_engine
    )

    new_total = total_uploaded + uploaded_count

    log_upload_summary(logger, uploaded_count, new_total)

    return new_total
