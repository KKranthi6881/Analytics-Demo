"""
Extract Zip data from the Zip API.
"""

import os
import sys
from logging import error, info
from time import sleep
from typing import Dict, Union

from utils import get_start_and_end_date, upload_events_to_snowflake, get_response

config_dict = os.environ.copy()

PAGE_SIZE = 100

def get_zip_vendors(start_epoch: int, end_epoch: int, table_name: str) -> list:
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
        response = get_response(params,page,table_name)
        if response.status_code == 200:
            response_json = response.json()
            response_list = response_json["list"]

            reports_list.extend(response_list)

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

    return reports_list


def zip_sandbox_vendors_extract() -> None:
    """Main function."""
    table_name = "vendors"
    # set start date and end date
    start_epoch, end_epoch = get_start_and_end_date()
    # get requests from endpoint
    extract_list = get_zip_vendors(start_epoch, end_epoch, table_name)
    # upload payload to snowflake
    upload_events_to_snowflake(extract_list, table_name)
