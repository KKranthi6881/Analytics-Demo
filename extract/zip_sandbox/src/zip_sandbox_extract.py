"""
Extract Zip data from the Zip API.
"""

import json
import os
import sys
from datetime import datetime
from logging import basicConfig, error, getLogger, info
from time import sleep
from typing import Dict, Tuple, Union

import requests
from gitlabdata.orchestration_utils import (
    snowflake_engine_factory,
    snowflake_stage_load_copy_remove,
)

config_dict = os.environ.copy()

# Sandbox DAG
ZIP_SANDBOX_API_KEY = config_dict.get("ZIP_SANDBOX_API_KEY")

HEADERS = {"Accept": "application/json", "Zip-Api-Key": f"{ZIP_SANDBOX_API_KEY}"}

BASE_URL = "https://api.ziphq.com/"

PAGE_SIZE = 100

TIMEOUT = 60


def get_start_and_end_date() -> Tuple[int, int]:
    """
    Get the start and end date and convert to epoch.
    """
    is_full_refresh = os.environ["is_full_refresh"]
    if is_full_refresh.lower() == "true":
        start_date = datetime(2023, 2, 1)  # This is the date when zip went live
    else:
        data_interval_start = os.environ["data_interval_start"]
        start_date = datetime.strptime(data_interval_start, "%Y-%m-%dT%H:%M:%S%z")

    data_interval_end = os.environ["data_interval_end"]
    end_date = datetime.strptime(data_interval_end, "%Y-%m-%dT%H:%M:%S%z")

    return int(start_date.timestamp()), int(end_date.timestamp())


def upload_events_to_snowflake(events) -> None:
    """Upload event payload to Snowflake"""
    upload_dict = {"data": events}

    schema_name = "zip_sandbox"
    stage_name = "zip_load_stage"
    table_name = "requests"
    json_dump_filename = "zip_sandbox_requests.json"
    upload_payload_to_snowflake(
        upload_dict, schema_name, stage_name, table_name, json_dump_filename
    )


def upload_payload_to_snowflake(
    payload: Dict,
    schema_name: str,
    stage_name: str,
    table_name: str,
    json_dump_filename: str = "to_upload.json",
):
    """
    Upload payload to Snowflake using snowflake_stage_load_copy_remove()
    """
    info("Uploading payload to Snowflake")
    loader_engine = snowflake_engine_factory(config_dict, "LOADER")
    with open(json_dump_filename, "w+", encoding="utf8") as upload_file:
        json.dump(payload, upload_file)

    snowflake_stage_load_copy_remove(
        json_dump_filename,
        f"{schema_name}.{stage_name}",
        f"{schema_name}.{table_name}",
        loader_engine,
    )
    loader_engine.dispose()


def get_zip_requests(start_epoch: int, end_epoch: int) -> list:
    """
    Get reports from the Zip API.
    """
    reports_list = []
    page = 1
    params: Dict[str, Union[int, str]] = {
        "last_updated_after": start_epoch,
        "last_updated_before": end_epoch,
        "page_size": PAGE_SIZE,
    }
    while True:
        info(f"Getting reports, extracting page {page}")
        response = requests.get(
            f"{BASE_URL}requests",
            headers=HEADERS,
            params=params,
            timeout=TIMEOUT,
        )
        if response.status_code == 200:
            response_json = response.json()
            response_list = response_json["list"]

            reports_list.extend(response_list)

            # reports_list.append(response_json["list"])

            # if the response contains "next_page_token" then paginate
            next_page_token = response_json.get("next_page_token")

            if next_page_token is not None:
                params = {
                    "last_updated_after": start_epoch,
                    "last_updated_before": end_epoch,
                    "page_size": PAGE_SIZE,
                    "page_token": next_page_token,
                }
                page += 1
            else:
                info("Extracted all records")
                break
        elif (
            response.status_code == 429
        ):  # if we hit rate limit, wait 60 seconds and try again
            info(
                f"Rate limit exceeded: {response.status_code}, waiting for 60 seconds before sending another request"
            )
            sleep(60)
        else:
            error(f"Error received: {response.status_code}")
            sys.exit(1)

    return reports_list


def main() -> None:
    """Main function."""
    # set start date and end date
    start_epoch, end_epoch = get_start_and_end_date()
    # get requests from endpoint
    reports_list = get_zip_requests(start_epoch, end_epoch)
    # upload payload to snowflake
    upload_events_to_snowflake(reports_list)


if __name__ == "__main__":
    basicConfig(stream=sys.stdout, level=20)
    getLogger("snowflake.connector.cursor").disabled = True
    main()
    info("Complete.")
