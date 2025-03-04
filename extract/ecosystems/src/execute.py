"""
Extracts data from the EcoSystems API event stream
"""
import datetime
import json
import pandas as pd
import sys
from logging import basicConfig, error, info
from os import environ as env
from typing import List
import csv
import requests
from dateutil import parser as date_parser
from ecosystems_utils import Config, JsonUtils
from fire import Fire
from gitlabdata.orchestration_utils import (
    snowflake_engine_factory,
    snowflake_stage_load_copy_remove,
)


config_dict = env.copy()
config = Config.from_env()
json_utils = JsonUtils()


def get_chunks(seq: List, size: int):
    """
    Splits a list into chunks of a given size.
    :param seq:
    :param size:
    :return:
    """
    return (seq[pos : pos + size] for pos in range(0, len(seq), size))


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
    # time.sleep(60)
    response = requests.get(
        page_token, auth=("api", config.api_key), timeout=config.request_timeout
    )
    return process_response(response)



def get_document(endpoint: dict, formatted_start_date, formatted_end_date) -> []:
    """
    Get document from the API
    """

    res = []
    offset = 0
    limit = 100

    have_records = True

    while have_records:
        info(F"OFFSET: {offset}, LIMIT: {limit}")

        base_url = f"{config.base_url}{endpoint.get('api_url')}"
        params = endpoint.get("params") % (
            formatted_start_date,
            formatted_end_date,
            offset,
            limit,
        )
        url = f"{base_url}?{params}"
        info(F"URL: {url}")

        response = json_utils.get_response_as_dict(url=url)

        if response.get("entries", None):
            flatten_json = json_utils.flatten_json(response)
            res.append(flatten_json)
            offset = limit + 1
            info(F"LEN(res): {len(res)}")
        else:
            info("No more responses for the document API")
            have_records = False

    return res

def get_cva(endpoint: dict) -> []:
    """
    Get document from the API (CVA report)
    """
    url = f"{config.base_url}{endpoint.get('api_url')}"
    info(F"URL: {url}")

    response = json_utils.get_response(url=url).text
    reader = csv.reader(response.split('\n'), delimiter=',')
    list_reader = list(reader)
    df = pd.DataFrame(list_reader[1:], columns=list_reader[0])
    return [x for x in df.to_dict(orient='records') if x['Document ID'] is not None]


def extract_endpoint_data(
    start_date: datetime.datetime, end_date: datetime.datetime
) -> None:
    """ """

    formatted_start_date = start_date.strftime("%Y-%m-%d")
    formatted_end_date = end_date.strftime("%Y-%m-%d")

    for endpoint in config.endpoints:
        results = []
        info(f"Endpoint to process: {endpoint.get('name')}")

        if endpoint.get("name") == "document":
            results = get_document(
                endpoint=endpoint,
                formatted_start_date=formatted_start_date,
                formatted_end_date=formatted_end_date,
            )

        if endpoint.get("name") == "cva":
            results = get_cva(endpoint=endpoint)

        file_count = 0
        info(F"....results: {len(results)}")

        # for group in get_chunks(results, 5000):
        #     file_count = file_count + 1
        #     file_name = f"ecosystems_{file_count}.json"
        #
        #     with open(file_name, mode="w", encoding=config.encoding) as outfile:
        #         json.dump(group, outfile)
        #
        #     upload_to_snowflake(file=file_name, table_name=endpoint.get("table_name"))


#
# def check_response(ecosystems_domains: list, event, start_date, end_date):
#     """
#     Checks if the API response is as expected.
#     :param start_date:
#     :param end_date:
#     :param event:
#     :param domain:
#     :return:
#     """
#
#     formatted_start_date = utils.format_datetime(start_date)
#     formatted_end_date = utils.format_datetime(end_date)
#
#     for domain in ecosystems_domains:
#         response_check = get_logs(
#             domain, event, formatted_start_date, formatted_end_date
#         )
#         info(f"Response Status {response_check.status_code}")
#         if response_check.status_code != 200:
#             error(f"Error getting logs, response {response_check.status_code} received")
#             return (
#                 True  # If the value returned is true then there was API response error
#             )
#     return False


def upload_to_snowflake(file: str, table_name: str) -> None:
    """
    Upload data to Snowflake
    """
    info("START: Uploading data to Snowflake")
    snowflake_engine = snowflake_engine_factory(config_dict, "LOADER")

    snowflake_stage_load_copy_remove(
        file=file,
        stage=f"{config.schema_name}.ecosystems_load",
        table_path=f"{config.schema_name}.{table_name}",
        engine=snowflake_engine,
        on_error="ABORT_STATEMENT",
    )
    info("END: Uploading data to Snowflake")


def load_endpoints():
    """
    CLI main function, starting point for setting up engine and processing data.
    """

    # This extends the time window to handle late processing on the API.


    end_date = date_parser.parse(config_dict["START_TIME"]) - datetime.timedelta(hours=config.overlapping_hours)
    start_date = end_date - datetime.timedelta(hours=config.backfill_hours)

    info(
        f"Running from {start_date.strftime('%Y-%m-%dT%H:%M:%S%z')} to {end_date.strftime('%Y-%m-%dT%H:%M:%S%z')}"
    )

    extract_endpoint_data(start_date=start_date, end_date=end_date)


if __name__ == "__main__":
    basicConfig(stream=sys.stdout, level=20)
    info("Start.")
    Fire(load_endpoints)
    info("Complete.")
