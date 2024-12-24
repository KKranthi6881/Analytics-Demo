"""
Test unit for MailGun
"""
from unittest.mock import patch

import pytest
from extract.mailgun.src.execute import Config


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
