"""
Test unit for MailGun
"""
import datetime
import json
import os
from os import environ as env
from unittest import mock
from unittest.mock import patch

import pytest
import requests
from extract.mailgun.src.execute import (
    Config,
    config_dict,
    get_chunks,
    get_date_range,
    get_logs,
    process_and_upload_results,
)


@pytest.fixture(autouse=True, name="set_env_variables")
def mock_settings_env_vars():
    """
    Simulate OS env. variables
    """
    with mock.patch.dict(os.environ, {"START_TIME": "2023-01-01T00:00:00Z"}):
        yield


def test_config_initialization():
    """
    Test config_initialization
    """
    config = Config(
        api_key="test_key",
        domains=["test.com"],
        base_url="https://test.com",
        request_timeout=60,
        encoding="utf-8",
    )
    assert config.api_key == "test_key"
    assert config.domains == ["test.com"]
    assert config.base_url == "https://test.com"
    assert config.request_timeout == 60


@pytest.mark.parametrize(
    "env_api_key, expected_api_key",
    [
        ("test_env_key", "test_env_key"),
        (None, None),
        ("test_env_key", "test_env_key"),
    ],
)
def test_config_from_env(env_api_key, expected_api_key):
    """
    Test config_from_env
    """
    with patch.dict(
        "os.environ", {"MAILGUN_API_KEY": env_api_key} if env_api_key else {}
    ):
        config = Config.from_env()
        assert config.api_key == expected_api_key
        assert config.domains == [
            "customers.gitlab.com",
            "mg.release.gitlab.net",
            "gitlab.io",
            "users.noreply.gitlab.com",
        ]
        assert config.base_url == "https://api.mailgun.net/v3"
        assert config.request_timeout == 120


def test_config_from_env_default_values():
    """
    Test config_from_env_default_values
    """
    with patch.dict("os.environ", clear=True):
        config = Config.from_env()
        assert config.api_key is None
        assert len(config.domains) == 4
        assert config.base_url == "https://api.mailgun.net/v3"
        assert config.request_timeout == 120


@pytest.mark.parametrize(
    "input_list, chunk_size, expected_chunks",
    [
        # Test with a list of 10 items and chunk size of 3
        (list(range(10)), 3, [[0, 1, 2], [3, 4, 5], [6, 7, 8], [9]]),
        # Test with an empty list
        ([], 3, []),
        # Test with chunk size larger than list length
        (list(range(10)), 15, [list(range(10))]),
        # Test with chunk size equal to list length
        (list(range(10)), 10, [list(range(10))]),
    ],
)
def test_get_chunks(input_list, chunk_size, expected_chunks):
    """
    Test the get_chunks function with various input scenarios:
    - Normal case with multiple chunks
    - Empty input list
    - Chunk size larger than list length
    - Chunk size equal to list length
    """
    chunks = list(get_chunks(input_list, chunk_size))
    assert chunks == expected_chunks


@patch("requests.get")
def test_get_logs(mock_get):
    """
    Test the get_logs function with mocked API response
    """
    # Test data setup
    test_data = {
        "items": [
            {"event": "delivered", "timestamp": 1234567890},
            {"event": "opened", "timestamp": 1234567891},
        ],
        "paging": {
            "next": "https://api.mailgun.net/v3/domain.com/events?page=next_token"
        },
    }

    # Mock response setup
    fake_response = requests.Response()
    fake_response.status_code = 200
    fake_response._content = json.dumps(test_data).encode("utf-8")
    mock_get.return_value = fake_response

    # Test parameters
    test_params = {
        "domain": "test.com",
        "event": "delivered",
        "formatted_start_date": "Wed, 01 Jan 2020 00:00:00 GMT",
        "formatted_end_date": "Thu, 02 Jan 2020 00:00:00 GMT",
    }

    # Execute function
    response = get_logs(**test_params)
    response_data = response.json()

    # Verify response structure and content
    assert response.status_code == 200
    assert isinstance(response_data, dict)
    assert all(key in response_data for key in ["items", "paging"])
    assert len(response_data["items"]) == len(test_data["items"])

    # Verify API call parameters
    config = Config.from_env()
    expected_params = {
        "url": f"{config.base_url}/{test_params['domain']}/events",
        "auth": ("api", str(config.api_key)),
        "timeout": config.request_timeout,
        "params": {
            "begin": test_params["formatted_start_date"],
            "end": test_params["formatted_end_date"],
            "ascending": "yes",
            "event": test_params["event"],
        },
    }

    mock_get.assert_called_once_with(**expected_params)


@pytest.mark.parametrize(
    "full_refresh, expected_start, expected_end, time_delta",
    [
        (True, datetime.datetime(2021, 2, 1), None, None),  # Full refresh case
        (
            False,
            None,
            None,
            datetime.timedelta(hours=13),
        ),  # Regular case with 13 hour window
    ],
)
def test_get_date_range(
    full_refresh, expected_start, expected_end, time_delta, set_env_variables
):
    """
    Test the get_date_range function for both full refresh and regular cases

    Args:
        full_refresh (bool): Flag indicating if full refresh is requested
        expected_start (datetime): Expected start date for full refresh
        expected_end (datetime): Expected end date for full refresh
        time_delta (timedelta): Expected time window for regular case
        set_env_variables (fixture): Pytest fixture for environment variables
    """
    # Setup test environment
    start_time = "2023-01-01T00:00:00Z"
    config_dict["START_TIME"] = start_time

    # Execute function under test
    start_date, end_date = get_date_range(full_refresh)

    # Verify results
    if full_refresh:
        assert start_date == expected_start, "Full refresh start date mismatch"
        assert isinstance(
            end_date, datetime.datetime
        ), "End date should be datetime object"
    else:
        # Verify date types
        assert isinstance(
            start_date, datetime.datetime
        ), "Start date should be datetime object"
        assert isinstance(
            end_date, datetime.datetime
        ), "End date should be datetime object"

        # Verify time window
        actual_delta = end_date - start_date
        assert (
            actual_delta == time_delta
        ), f"Expected time window of {time_delta}, got {actual_delta}"

    # Verify date range validity
    assert (
        end_date >= start_date
    ), "End date must be greater than or equal to start date"
