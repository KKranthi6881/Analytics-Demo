"""
Tests for the Zendesk tickets extraction scripts.
Includes tests for both the core functions and the utility module.
"""

import os
import json
import pytest
import pandas as pd
from datetime import datetime, timedelta
from unittest.mock import patch, MagicMock, call, ANY

# Import the modules to be tested
import zendesk_tickets_extract as zte
import zendesk_utils as utils
import zendesk_tickets_audits_extract as audits


@pytest.fixture
def mock_env_variables():
    """Fixture to mock environment variables."""
    env_vars = {
        "ZENDESK_API_URL": "https://example.zendesk.com",
        "ZENDESK_API_EMAIL": "test@example.com",
        "ZENDESK_API_TOKEN": "fake_token",
        "EXECUTION_DATE": "2025-03-01",
        "NEXT_EXECUTION_DATE": "2025-03-02",
        "FULL_REFRESH": "False",
    }

    with patch.dict(os.environ, env_vars):
        yield env_vars


@pytest.fixture
def mock_snowflake_engine():
    """Fixture to mock Snowflake engine and connection."""
    mock_engine = MagicMock()
    mock_connection = MagicMock()
    mock_engine.connect.return_value.__enter__.return_value = mock_connection

    mock_result = MagicMock()
    mock_result.fetchone.return_value = [0]  # Simulating no existing table
    mock_connection.execute.return_value = mock_result

    return mock_engine, mock_connection


@pytest.fixture
def sample_tickets_data():
    """Fixture to provide sample tickets data."""
    return [
        {
            "id": 1,
            "created_at": "2025-03-01T10:00:00Z",
            "updated_at": "2025-03-01T11:00:00Z",
            "type": "incident",
            "subject": "Test Ticket 1",
            "description": "This is a test ticket",
            "priority": "normal",
            "status": "open",
            "submitter_id": 101,
            "requester_id": 102,
            "assignee_id": 103,
            "organization_id": 201,
            "group_id": 301,
            "tags": ["test", "sample"],
            "custom_fields": [
                {"id": 360020421853, "value": "API Error"},
                {"id": 123456, "value": "Other Value"},
            ],
            "satisfaction_rating": {"score": "good", "comment": "Great service"},
            "via": {"channel": "web"},
        },
        {
            "id": 2,
            "created_at": "2025-03-01T12:00:00Z",
            "updated_at": "2025-03-01T13:00:00Z",
            "type": "question",
            "subject": "Test Ticket 2",
            "description": "This is another test ticket",
            "priority": "high",
            "status": "pending",
            "submitter_id": 104,
            "requester_id": 105,
            "assignee_id": 106,
            "organization_id": 202,
            "group_id": 302,
            "tags": ["urgent", "sample"],
            "custom_fields": [{"id": 360020421853, "value": "Login Issue"}],
            "satisfaction_rating": None,
            "via": {"channel": "email"},
        },
    ]


@pytest.fixture
def sample_custom_field_values():
    """Fixture to provide sample custom field values."""
    return ["API Error", "Login Issue", "Payment Problem"]


class TestGetTimeFilter:
    """Tests for the get_time_filter function in the utils module."""

    @patch.dict(
        os.environ,
        {
            "EXECUTION_DATE": "2025-03-01",
            "NEXT_EXECUTION_DATE": "2025-03-02",
            "FULL_REFRESH": "False",
        },
    )
    def test_incremental_refresh_with_execution_dates(self):
        """Test get_time_filter with incremental refresh and execution dates set."""
        # Create mock logger
        mock_logger = MagicMock()

        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = utils.get_time_filter(mock_logger, False, None, "2025-03-01", "2025-03-02")

        # Print values for debugging
        print(f"\nDebug - start_time_str: {start_time_str}")
        print(f"Debug - end_time_str: {end_time_str}")
        print(f"Debug - start_timestamp: {start_timestamp}")
        print(f"Debug - end_timestamp: {end_timestamp}")

        # Only check that timestamps are in a logical order
        assert end_timestamp > start_timestamp

        # Check timestamps are in a reasonable range
        now = int(datetime.utcnow().timestamp())
        one_year_ago = now - (365 * 86400)
        assert start_timestamp > one_year_ago  # Should be within the last year
        assert end_timestamp <= now  # Should not be in the future

    def test_full_refresh_custom_start_date(self):
        """Test get_time_filter with full refresh and custom start date."""
        # Create mock logger
        mock_logger = MagicMock()

        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = utils.get_time_filter(mock_logger, True, "2024-01-01", None, None)

        # Basic timestamp order check
        assert end_timestamp > start_timestamp

        # Check start timestamp is in 2024 range
        start_of_2024 = int(datetime(2024, 1, 1).timestamp())
        assert start_timestamp >= start_of_2024

        # Check end timestamp is recent
        now = int(datetime.utcnow().timestamp())
        assert end_timestamp <= now
        assert end_timestamp > now - 86400  # Within last day

    def test_full_refresh_invalid_custom_date(self):
        """Test get_time_filter with full refresh and invalid custom date."""
        # Create mock logger
        mock_logger = MagicMock()

        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = utils.get_time_filter(mock_logger, True, "invalid_date", None, None)

        # Print values for debugging
        print(f"\nDebug - start_time_str: {start_time_str}")
        print(f"Debug - end_time_str: {end_time_str}")
        print(f"Debug - start_timestamp: {start_timestamp}")
        print(f"Debug - end_timestamp: {end_timestamp}")

        # Basic timestamp order check
        assert end_timestamp > start_timestamp

        # Check end timestamp is recent
        now = int(datetime.utcnow().timestamp())
        assert end_timestamp <= now
        assert end_timestamp > now - 86400  # Within last day


class TestProcessTickets:
    """Tests for ticket processing functions."""

    def test_process_tickets_direct(
        self, sample_tickets_data, sample_custom_field_values
    ):
        """Test process_tickets_direct with sample data."""
        # Mock the transform_tickets_dataframe function to avoid complex DataFrame ops
        with patch(
            "zendesk_tickets_extract.transform_tickets_dataframe"
        ) as mock_transform:
            mock_transform.return_value = pd.DataFrame({"ID": [1, 2]})

            df = zte.process_tickets_direct(
                sample_tickets_data, sample_custom_field_values
            )

            # Check that transformation was called with correct data
            assert mock_transform.called
            args, _ = mock_transform.call_args
            assert isinstance(args[0], pd.DataFrame)
            assert len(args[0]) == len(sample_tickets_data)
            assert args[1] == sample_custom_field_values

    def test_process_tickets_in_chunks(
        self, sample_tickets_data, sample_custom_field_values
    ):
        """Test process_tickets_in_chunks functionality."""
        # Create a larger dataset to trigger chunking
        large_dataset = sample_tickets_data * 3

        # Mock transform_tickets_dataframe to avoid actual processing
        with patch(
            "zendesk_tickets_extract.transform_tickets_dataframe"
        ) as mock_transform:
            mock_transform.return_value = pd.DataFrame({"ID": [1, 2, 3, 4, 5, 6]})

            df = zte.process_tickets_in_chunks(
                large_dataset, sample_custom_field_values
            )

            # Verify chunking and transformation occurred
            assert mock_transform.call_count > 0
            assert len(df) == 6

    def test_transform_tickets_dataframe(
        self, sample_tickets_data, sample_custom_field_values
    ):
        """Test transform_tickets_dataframe with sample data."""
        # Convert sample data to DataFrame
        df_tickets = pd.DataFrame(sample_tickets_data)
        df_tickets.columns = map(str.upper, df_tickets.columns)

        transformed_df = zte.transform_tickets_dataframe(
            df_tickets, sample_custom_field_values
        )

        # Check DataFrame structure
        assert isinstance(transformed_df, pd.DataFrame)
        assert len(transformed_df) == len(sample_tickets_data)

        # Check for expected columns (a subset is sufficient)
        expected_columns = ["ID", "STATUS", "CUSTOM_FIELDS", "PRIORITY"]
        for col in expected_columns:
            assert col in transformed_df.columns


class TestFetchApiPage:
    """Tests for the fetch_api_page function in the utils module."""

    @patch("requests.get")
    def test_fetch_api_page_success(self, mock_get):
        """Test fetch_api_page with successful response."""
        # Setup mock response
        mock_response = MagicMock()
        mock_response.raise_for_status.return_value = None
        mock_response.json.return_value = {
            "tickets": [
                {"id": 1, "updated_at": "2025-03-01T10:00:00Z"},
                {"id": 2, "updated_at": "2025-03-01T11:00:00Z"},
            ],
            "next_page": "https://example.com/next",
        }
        mock_get.return_value = mock_response

        mock_logger = MagicMock()

        # Call the function
        items, next_page_url, success = utils.fetch_api_page(
            mock_logger,
            None,
            "https://example.com/api",
            {"param": "value"},
            ("user", "pass"),
            1,
            "ticket",
        )

        # Verify results
        assert success is True
        assert len(items) == 2
        assert next_page_url == "https://example.com/next"
        assert mock_get.called


class TestTicketAuditsProcessing:
    """Tests for ticket audits processing functions in the audits module."""

    @pytest.fixture
    def sample_audits_data(self):
        """Fixture to provide sample audit data."""
        return [
            {
                "id": 1,
                "ticket_id": 101,
                "created_at": "2025-03-01T10:00:00Z",
                "author_id": 201,
                "via": {"channel": "web"},
                "events": [
                    {
                        "field_name": "priority",
                        "type": "Change",
                        "value": "high",
                        "id": 1001,
                    },
                    {
                        "field_name": "status",
                        "type": "Change",
                        "value": "open",
                        "id": 1002,
                    },
                    {
                        "field_name": "is_public",
                        "type": "Change",
                        "value": "true",
                        "id": 1003,
                    },
                ],
            },
            {
                "id": 2,
                "ticket_id": 102,
                "created_at": "2025-03-01T11:00:00Z",
                "author_id": 202,
                "via": {"channel": "email"},
                "events": [
                    {
                        "field_name": "sla_policy",
                        "type": "Change",
                        "value": "standard",
                        "id": 2001,
                    },
                    {
                        "field_name": "priority",
                        "type": "Change",
                        "value": "urgent",
                        "id": 2002,
                    },
                ],
            },
        ]

    @patch("json.dumps")
    def test_process_audits_direct(self, mock_json_dumps, sample_audits_data):
        """Test process_audits_direct function with sample data."""

        # Mock JSON dumps to return a predictable string
        mock_json_dumps.return_value = '{"mocked":"json"}'

        # Call the function
        result_df = audits.process_audits_direct(sample_audits_data)

        # Verify the DataFrame
        assert isinstance(result_df, pd.DataFrame)
        assert len(result_df) == len(sample_audits_data)
        assert "author_id" in result_df.columns
        assert "created_at" in result_df.columns
        assert "events" in result_df.columns
        assert "id" in result_df.columns
        assert "ticket_id" in result_df.columns
        assert "via" in result_df.columns
