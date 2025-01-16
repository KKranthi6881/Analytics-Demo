"""
Extracts data from the MailGun API event stream
"""
import datetime
import json
import sys
import time
from dataclasses import dataclass
from email import utils
from logging import basicConfig, error, getLogger, info
from os import environ as env
from typing import Dict, List, Any

import requests
from dateutil import parser as date_parser
from fire import Fire
from gitlabdata.orchestration_utils import (
    snowflake_engine_factory,
    snowflake_stage_load_copy_remove,
)
from requests.exceptions import SSLError

config_dict = env.copy()


@dataclass
class Config:
    """
    Configuration class
    """

    api_key: str
    domains: List[str]
    base_url: str
    request_timeout: int
    encoding: str
    schema_name: str = "mailgun"
    table_name: str = "events"

    @classmethod
    def from_env(cls):
        """
        Get the values
        """
        return cls(
            api_key=env.get("MAILGUN_API_KEY"),
            domains=[
                "customers.gitlab.com",
                "mg.release.gitlab.net",
                "gitlab.io",
                "users.noreply.gitlab.com",
            ],
            base_url="https://api.mailgun.net/v3",
            request_timeout=120,
            encoding="utf-8",
        )


config = Config.from_env()


def get_chunks(seq: List, size: int):
    """

    :param seq:
    :param size:
    :return:
    """
    return (seq[pos : pos + size] for pos in range(0, len(seq), size))


def get_logs(
    domain: str, event: str, formatted_start_date: str, formatted_end_date: str
) -> requests.Response:
    """
    Small convenience wrapper function for mailgun event requests,
    :param domain:
    :param event:
    :param formatted_start_date:
    :param formatted_end_date:
    :return:
    """
    return requests.get(
        url=f"{config.base_url}/{domain}/events",
        auth=("api", str(config.api_key)),
        timeout=config.request_timeout,
        params={
            "begin": formatted_start_date,
            "end": formatted_end_date,
            "ascending": "yes",
            "event": event,
        },
    )

def flatten_json(data: Dict) -> Dict:
    """Flatten nested JSON structure into a single level dictionary."""
    flattened = {}

    def flatten(x: Any, name: str = "") -> None:
        if isinstance(x, dict):
            for key in x:
                flatten(x[key], f"{name}{key}_")
        elif isinstance(x, list):
            for i, item in enumerate(x):
                flatten(item, f"{name}{i}_")
        else:
            flattened[name[:-1]] = x

    flatten(data)
    return flattened

def process_response(response: requests.Response) -> tuple:
    """
    Process API response and extract items and next page token

    Args:
        response: API response object
    Returns:
        Tuple containing list of items and next page token
    """
    try:
        data = response.json()
    except json.decoder.JSONDecodeError:
        error("No response received")
        return [], None

    items = data.get("items", [])
    page_token = data.get("paging", {}).get("next")

    return items, page_token


def handle_empty_response(page_token: str) -> tuple:
    """
    Handle empty response by retrying once

    Args:
        page_token: Token for the page to retry
    Returns:
        Tuple containing list of items and next page token
    """
    info("Empty response received, retrying")
    time.sleep(60)
    response = requests.get(
        page_token, auth=("api", config.api_key), timeout=config.request_timeout
    )
    return process_response(response)


def get_paginated_response(page_token: str) -> requests.Response:
    """
    Get response for a page token with SSL error handling

    Args:
        page_token: Token for the page to fetch
    Returns:
        API response
    """
    try:
        return requests.get(
            page_token, auth=("api", config.api_key), timeout=config.request_timeout
        )
    except SSLError:
        error("SSL error received, waiting 30 seconds before retrying")
        time.sleep(30)
        return requests.get(
            page_token, auth=("api", config.api_key), timeout=config.request_timeout
        )


def extract_logs(
    event: str, start_date: datetime.datetime, end_date: datetime.datetime
) -> List[Dict]:
    """
    Requests and retrieves the event logs for a particular event.

    Args:
        event: Type of event to fetch
        start_date: Start date for fetching logs
        end_date: End date for fetching logs
    Returns:
        List of event log dictionaries
    """
    page_token = None
    all_results: List[Dict] = []

    formatted_start_date = utils.format_datetime(start_date)
    formatted_end_date = utils.format_datetime(end_date)

    for domain in config.domains:
        while True:
            if page_token:
                response = get_paginated_response(page_token)
            else:
                response = get_logs(
                    domain, event, formatted_start_date, formatted_end_date
                )

            items, page_token = process_response(response)

            if not items:
                if page_token:
                    items, page_token = handle_empty_response(page_token)
                    if not items:
                        break
                else:
                    break

            if items:
                first_timestamp = items[0].get("timestamp")
                str_stamp = datetime.datetime.fromtimestamp(first_timestamp).strftime(
                    "%d-%m-%Y %H:%M:%S.%f"
                )
                info(f"Processed data starting on {str_stamp}")

                all_results.extend(items)

            if not page_token:
                break

    return [flatten_json(x) for x in all_results]


def check_response(mailgun_domains: list, event, start_date, end_date):
    """
    Checks if the API response is as expected.
    :param start_date:
    :param end_date:
    :param event:
    :param domain:
    :return:
    """

    formatted_start_date = utils.format_datetime(start_date)
    formatted_end_date = utils.format_datetime(end_date)

    for domain in mailgun_domains:
        response_check = get_logs(
            domain, event, formatted_start_date, formatted_end_date
        )
        info(f"Response Status {response_check.status_code}")
        if response_check.status_code != 200:
            error(f"Error getting logs, response {response_check.status_code} received")
            return (
                True  # If the value returned is true then there was API response error
            )
    return False


def upload_to_snowflake(file: str, event: str) -> None:
    """
    Upload data to Snowflake
    """
    snowflake_engine = snowflake_engine_factory(config_dict, "LOADER")

    snowflake_stage_load_copy_remove(
        file=file,
        stage=f"{config.schema_name}.mailgun_load",
        table_path=f"{config.schema_name}.{config.table_name}",
        engine=snowflake_engine,
        on_error="ABORT_STATEMENT",
    )


def get_date_range(full_refresh: bool) -> tuple[datetime.datetime, datetime.datetime]:
    """
    Determine the date range for log extraction based on refresh type

    Args:
        full_refresh: Whether to do a full historical refresh
    Returns:
        Tuple of start_date and end_date
    """
    if full_refresh:
        return datetime.datetime(2021, 2, 1), datetime.datetime.now()

    start_date = date_parser.parse(config_dict["START_TIME"]) - datetime.timedelta(hours=2)
    end_date = start_date + datetime.timedelta(hours=13)
    return start_date, end_date


def process_and_upload_results(results: List[Dict], event: str) -> None:
    """
    Process results and upload to Snowflake in chunks

    Args:
        results: List of event log dictionaries
        event: Type of event being processed
    """
    info(f"Results length: {len(results)}")

    for file_count, group in enumerate(get_chunks(results, 5000), 1):
        file_name = f"{event}_{file_count}.json"

        with open(file_name, mode="w", encoding=config.encoding) as outfile:
            json.dump(group, outfile)

        upload_to_snowflake(file=file_name, event=event)


def load_event_logs(event: str, full_refresh: bool = False) -> None:
    """
    CLI main function, starting point for setting up engine and processing data.

    Args:
        event: Type of event to process
        full_refresh: Whether to do a full historical refresh
    """
    start_date, end_date = get_date_range(full_refresh)

    info(
        f"Running from {start_date.strftime('%Y-%m-%dT%H:%M:%S%z')} "
        f"to {end_date.strftime('%Y-%m-%dT%H:%M:%S%z')}"
    )

    if check_response(config.domains, event, start_date, end_date):
        sys.exit(1)

    info("Extracting logs")
    results = extract_logs(event, start_date, end_date)
    process_and_upload_results(results, event)


if __name__ == "__main__":
    info("Start.")
    basicConfig(stream=sys.stdout, level=20)
    # getLogger("snowflake.connector.cursor").disabled = True
    Fire({"load_event_logs": load_event_logs})
    info("Complete.")
