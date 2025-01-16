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


def get_zip_agreements(table_name: str, vendors_list: list) -> list:
    """
    Get agreements from the Zip API.
    """
    info(f"Extracting agreements for {len(vendors_list)} vendors")
    agreements_list = []
    for vendor_id in vendors_list:

        page = 1
        params: Dict[str, Union[int, str]] = {
            "vendor_id": vendor_id,
            "page_size": PAGE_SIZE,
        }
        while True:
            response = get_response(params, page, table_name)
            if response.status_code == 200:

                response_list, next_page_token = extract_json_and_next_page_token(
                    response
                )

                agreements_list.extend(response_list)

                if next_page_token is not None:
                    params = {
                        "vendor_id": vendor_id,
                        "page_size": PAGE_SIZE,
                        "page_token": next_page_token,
                    }
                    page += 1
                else:
                    info("Extracted all agreements")
                    break

    return agreements_list


def get_zip_vendor_id_from_requests(
    start_epoch: int, end_epoch: int, table_name: str
) -> list:

    """
    Get vendor information from the Zip API using request IDs.
    """
    info("Extracting the list of vendors from the requests")
    vendor_list = []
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

            # Extract vendor IDs from the response
            for response in response_list:
                print(response)
                if response["vendor"]["id"] is not None:
                    vendor_list.append(response["vendor"]["id"])

            if next_page_token is not None:
                params = {
                    "last_updated_after": start_epoch,
                    "last_updated_before": end_epoch,
                    "page_size": PAGE_SIZE,
                    "page_token": next_page_token,
                }
                page += 1
            else:
                info("Extracted all vendor id's")
                break

    return vendor_list


def zip_sandbox_agreements_extract() -> None:
    """Main function."""
    table_name = "agreements"
    # set start date and end date
    start_epoch, end_epoch = get_start_and_end_date()
    # get vendor ids from requests
    vendors_list = get_zip_vendor_id_from_requests(
        start_epoch=start_epoch, end_epoch=end_epoch, table_name="requests"
    )
    # get agreements from endpoint
    extract_list = get_zip_agreements(table_name, vendors_list)
    # upload payload to snowflake
    upload_events_to_snowflake(extract_list, table_name)
