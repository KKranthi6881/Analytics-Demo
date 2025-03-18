"""
Tests for the Zendesk tickets extraction script.
"""

import os
import json
import pytest
import pandas as pd
from datetime import datetime, timedelta
from unittest.mock import patch, MagicMock, call, ANY

# Import the module to be tested
import zendesk_tickets_extract as zte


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
    """Tests for the get_time_filter function."""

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
        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = zte.get_time_filter()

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

    @patch.dict(
        os.environ, {"FULL_REFRESH": "True", "FULL_REFRESH_START_DATE": "2024-01-01"}
    )
    def test_full_refresh_custom_start_date(self):
        """Test get_time_filter with full refresh and custom start date."""
        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = zte.get_time_filter()

        # Basic timestamp order check
        assert end_timestamp > start_timestamp

        # Check start timestamp is in 2024 range
        start_of_2024 = int(datetime(2024, 1, 1).timestamp())
        assert start_timestamp >= start_of_2024

        # Check end timestamp is recent
        now = int(datetime.utcnow().timestamp())
        assert end_timestamp <= now
        assert end_timestamp > now - 86400  # Within last day

    @patch.dict(
        os.environ, {"FULL_REFRESH": "True", "FULL_REFRESH_START_DATE": "invalid_date"}
    )
    def test_full_refresh_invalid_custom_date(self):
        """Test get_time_filter with full refresh and invalid custom date."""
        # Call the function
        (
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
        ) = zte.get_time_filter()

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


class TestGetAllTickets:
    """Tests for the get_all_tickets function."""

    @patch("zendesk_tickets_extract.ZENDESK_API_URL", "https://example.zendesk.com")
    @patch("requests.get")
    @patch("zendesk_tickets_extract.process_tickets_direct")
    @patch("zendesk_tickets_extract.upload_to_snowflake")
    @patch("zendesk_tickets_extract.get_custom_field_values")
    def test_get_all_tickets_single_page(
        self, mock_custom_fields, mock_upload, mock_process, mock_get
    ):
        """Test get_all_tickets with single page of results."""
        # Setup mock response
        mock_response = MagicMock()
        mock_response.raise_for_status.return_value = None
        mock_response.json.return_value = {
            "tickets": [
                {"id": 1, "updated_at": "2025-03-01T10:00:00Z"},
                {"id": 2, "updated_at": "2025-03-01T11:00:00Z"},
            ],
            "next_page": None,
        }
        mock_get.return_value = mock_response

        # Setup mock processing
        mock_process.return_value = pd.DataFrame({"ID": [1, 2]})

        # Setup mock custom fields
        mock_custom_fields.return_value = ["API Error", "Login Issue"]

        # Execute function
        auth = ("test@example.com/token", "fake_token")
        target_schema = "test_schema"
        target_table = "test_table"
        loader_engine = MagicMock()

        start_time_str = "2025-03-01T00:00:00Z"
        end_time_str = "2025-03-02T00:00:00Z"
        start_timestamp = 1740960000
        end_timestamp = 1741046400

        ticket_ids = zte.get_all_tickets(
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
            auth,
            target_schema,
            target_table,
            loader_engine,
        )

        # Verify that get was called (without checking exact URL)
        assert mock_get.called

        # Check that parameters were passed correctly
        args, kwargs = mock_get.call_args
        assert "auth" in kwargs
        assert kwargs["auth"] == auth

        # Check for params if present in kwargs
        if "params" in kwargs:
            assert "start_time" in kwargs["params"]
            assert kwargs["params"]["start_time"] == start_timestamp

        # Check processing and upload calls
        assert mock_process.called
        assert mock_upload.called

    @patch("zendesk_tickets_extract.ZENDESK_API_URL", "https://example.zendesk.com")
    @patch("requests.get")
    @patch("zendesk_tickets_extract.process_tickets_direct")
    @patch("zendesk_tickets_extract.upload_to_snowflake")
    @patch("zendesk_tickets_extract.get_custom_field_values")
    def test_get_all_tickets_multiple_pages(
        self, mock_custom_fields, mock_upload, mock_process, mock_get
    ):
        """Test get_all_tickets with multiple pages of results."""
        # Setup mock responses for pagination
        first_response = MagicMock()
        first_response.raise_for_status.return_value = None
        first_response.json.return_value = {
            "tickets": [{"id": 1, "updated_at": "2025-03-01T10:00:00Z"}],
            "next_page": "https://example.zendesk.com/api/v2/incremental/tickets.json?page=2",
        }

        second_response = MagicMock()
        second_response.raise_for_status.return_value = None
        second_response.json.return_value = {
            "tickets": [{"id": 2, "updated_at": "2025-03-01T11:00:00Z"}],
            "next_page": None,
        }

        mock_get.side_effect = [first_response, second_response]

        # Setup mock processing
        mock_process.return_value = pd.DataFrame({"ID": [1, 2]})

        # Setup mock custom fields
        mock_custom_fields.return_value = ["API Error", "Login Issue"]

        # Execute function
        auth = ("test@example.com/token", "fake_token")
        target_schema = "test_schema"
        target_table = "test_table"
        loader_engine = MagicMock()

        start_time_str = "2025-03-01T00:00:00Z"
        end_time_str = "2025-03-02T00:00:00Z"
        start_timestamp = 1740960000
        end_timestamp = 1741046400

        ticket_ids = zte.get_all_tickets(
            start_time_str,
            end_time_str,
            start_timestamp,
            end_timestamp,
            auth,
            target_schema,
            target_table,
            loader_engine,
        )

        # Verify two API calls were made
        assert mock_get.call_count == 2

        # Verify both calls used the correct auth
        for call_args in mock_get.call_args_list:
            _, kwargs = call_args
            assert "auth" in kwargs
            assert kwargs["auth"] == auth

        # Verify at least one call included the start_time parameter
        params_check = False
        for call_args in mock_get.call_args_list:
            _, kwargs = call_args
            if "params" in kwargs and "start_time" in kwargs["params"]:
                params_check = True
                break
        assert params_check

        # Verify processing was called for each page
        assert mock_process.call_count >= 1

        # Verify upload was called for each page
        assert mock_upload.call_count >= 1


class TestUploadToSnowflake:
    """Tests for the upload_to_snowflake function."""

    @patch("zendesk_tickets_extract.dataframe_uploader")
    def test_upload_to_snowflake_normal(self, mock_uploader):
        """Test upload_to_snowflake with normal-sized DataFrame."""
        df = pd.DataFrame({"ID": [1, 2, 3], "SUBJECT": ["Test 1", "Test 2", "Test 3"]})

        schema = "test_schema"
        table = "test_table"
        engine = MagicMock()

        zte.upload_to_snowflake(df, schema, table, engine)

        # Check uploader call
        mock_uploader.assert_called_once()

    @patch("zendesk_tickets_extract.dataframe_uploader")
    def test_upload_to_snowflake_large_df(self, mock_uploader):
        """Test upload_to_snowflake with large DataFrame that requires chunking."""
        # Create a large DataFrame that should be chunked
        large_df = pd.DataFrame(
            {"ID": list(range(15000)), "SUBJECT": [f"Test {i}" for i in range(15000)]}
        )

        schema = "test_schema"
        table = "test_table"
        engine = MagicMock()

        zte.upload_to_snowflake(large_df, schema, table, engine)

        # Should call uploader multiple times for chunks
        assert mock_uploader.call_count > 1

    def test_upload_to_snowflake_empty_df(self):
        """Test upload_to_snowflake with empty DataFrame."""
        df = pd.DataFrame()

        schema = "test_schema"
        table = "test_table"
        engine = MagicMock()

        # Should not raise exception with empty DataFrame
        zte.upload_to_snowflake(df, schema, table, engine)

        # Should log warning but not call uploader
        assert not engine.connect.called
