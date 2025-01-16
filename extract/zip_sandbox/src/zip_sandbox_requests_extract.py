"""
Extract Zip data from the Zip API.
"""

import os
from logging import info
from typing import Dict, Union

from zip_sandbox_utils import (
    extract_json_and_next_page_token,
    get_response,
    get_start_and_end_date,
    upload_events_to_snowflake,
)

config_dict = os.environ.copy()

PAGE_SIZE = 100


def get_zip_requests(start_epoch: int, end_epoch: int, table_name: str) -> list:
    """
    Get requests from the Zip API.
    """
    info(f"Extracting requests")
    reports_list = []
    page = 1
    params: Dict[str, Union[int, str]] = {
        "last_updated_after": start_epoch,
        "last_updated_before": end_epoch,
        "page_size": PAGE_SIZE,
    }
    while True:
        response = get_response(params, page, table_name)
        if response.status_code == 200:

            response_list, next_page_token = extract_json_and_next_page_token(response)

            reports_list.extend(response_list)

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

    return reports_list


def zip_sandbox_requests_extract() -> None:
    """Main function."""
    table_name = "requests"
    # set start date and end date
    start_epoch, end_epoch = get_start_and_end_date()
    # get requests from endpoint
    reports_list = get_zip_requests(start_epoch, end_epoch, table_name)
    # upload payload to snowflake
    upload_events_to_snowflake(reports_list, table_name)
