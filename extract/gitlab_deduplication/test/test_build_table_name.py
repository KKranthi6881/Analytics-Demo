import os
import unittest
from unittest.mock import patch, MagicMock
from datetime import datetime
import sys
import yaml


sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from main import (
    build_table_name,
    create_table_name,
)


class TestGitlabDeduplication(unittest.TestCase):
    def test_build_table_name(self):
        self.assertEqual(
            build_table_name("prefix_", "table", "_suffix"), "prefix_table_suffix"
        )
        self.assertEqual(build_table_name(table_name="table"), "table")
        self.assertEqual(build_table_name("prefix_", "table"), "prefix_table")
        self.assertEqual(
            build_table_name(table_name="table", table_suffix="_suffix"), "table_suffix"
        )

    def create_table_name(self):
        with patch("main.datetime") as mock_datetime:
            mock_datetime.now.return_value = datetime(2023, 5, 1)
            bkp, original = create_table_name("prefix_", "table")
            self.assertEqual(bkp, "prefix_table_20230501")
            self.assertEqual(original, "prefix_table")


if __name__ == "__main__":
    unittest.main()
