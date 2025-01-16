"""
Test unit for MailGun
"""
import json
import os
from unittest import mock
from unittest.mock import patch

import pytest
import requests
from extract.mailgun.src.execute import (
    Config,
    enrich_json,
    flatten_json,
    get_chunks,
    get_logs,
    prepare_data,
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
    "input_data, expected_output",
    [
        ({"a": 1, "b": {"c": 2, "d": {"e": 3}}}, {"a": 1, "b_c": 2, "b_d_e": 3}),
        ({"x": [1, 2, {"y": 3}]}, {"x_0": 1, "x_1": 2, "x_2_y": 3}),
        (
            {"p": "test", "q": {"r": [{"s": 1}, {"t": 2}]}},
            {"p": "test", "q_r_0_s": 1, "q_r_1_t": 2},
        ),
        ({}, {}),
    ],
)
def test_flatten_json(input_data, expected_output):
    """
    Test the flatten_json function with various input scenarios:
    - Nested dictionary
    - Dictionary with list
    - Complex nested structure
    - Empty dictionary
    """
    result = flatten_json(input_data)
    assert result == expected_output


@pytest.mark.parametrize(
    "input_data, enrichment_data, expected_output",
    [
        (
            {"event": "delivered", "recipient": "user@example.com"},
            ("domain", "example.com"),
            {
                "event": "delivered",
                "recipient": "user@example.com",
                "domain": "example.com",
            },
        ),
        (
            {"message_id": "123", "timestamp": 1234567890},
            ("source", "mailgun"),
            {"message_id": "123", "timestamp": 1234567890, "source": "mailgun"},
        ),
        ({}, ("empty_field", None), {"empty_field": None}),
    ],
)
def test_enrich_json(input_data, enrichment_data, expected_output):
    """
    Test the enrich_json function with various input scenarios:
    - Normal case with existing data
    - Adding a new field to existing data
    - Adding a field to an empty dictionary
    """
    result = enrich_json(input_data, enrichment_data)
    assert result == expected_output


@pytest.mark.parametrize(
    "invalid_input, invalid_enrichment",
    [
        ("not a dict", ("key", "value")),
        ({"key": "value"}, "not a tuple"),
        ({"key": "value"}, ("key",)),
        ({"key": "value"}, ("key", "value", "extra")),
    ],
)
def test_enrich_json_invalid_inputs(invalid_input, invalid_enrichment):
    """
    Test the enrich_json function with invalid inputs to ensure it raises appropriate exceptions
    """
    with pytest.raises((TypeError, ValueError)):
        enrich_json(invalid_input, invalid_enrichment)


@pytest.mark.parametrize(
    "input_data, expected_output",
    [
        (
            [
                {"event": "delivered", "recipient": {"email": "user@example.com"}},
                {"event": "opened", "message": {"headers": {"subject": "Test"}}},
            ],
            [
                {"event": "delivered", "recipient_email": "user@example.com"},
                {"event": "opened", "message_headers_subject": "Test"},
            ],
        ),
        (
            [
                {"event": "clicked", "url": "https://example.com", "ip": "192.168.1.1"},
                {
                    "event": "complained",
                    "domain": "example.com",
                    "timestamp": 1234567890,
                },
            ],
            [
                {"event": "clicked", "url": "https://example.com", "ip": "192.168.1.1"},
                {
                    "event": "complained",
                    "domain": "example.com",
                    "timestamp": 1234567890,
                },
            ],
        ),
        ([], []),  # Test with empty input
    ],
)
def test_prepare_data(input_data, expected_output):
    """
    Test the prepare_data function with various input scenarios:
    - Normal case with nested structures
    - Case with flat structures
    - Empty input
    """
    result = prepare_data(input_data)
    assert result == expected_output

    # Verify that the output is a list of dictionaries
    assert isinstance(result, list)
    assert all(isinstance(item, dict) for item in result)

    # Verify that all nested structures are flattened
    for item in result:
        assert all(not isinstance(value, (dict, list)) for value in item.values())
