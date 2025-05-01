"""
Tweak test_path as due to script execution way in Airflow,
can't touch the original code
"""

import os
import sys

test_paths = [
    "extract/saas_usage_ping",
    "extract/level_up_thought_industries/src",
    "extract/adaptive/src",
    "extract/data_classification",
    "extract/gitlab_data_yaml",
    "extract/kantata/src",
    "extract/zip_sandbox/src",
    "extract/hackerone/src",
    "extract/ecosystems/src",
    "extract/mailgun/src",
    "extract/zendesk/src",
]
absolute_test_path = os.path.dirname(os.path.realpath(__file__))

for test_path in test_paths:
    testing_full_path = (
        absolute_test_path[: absolute_test_path.find("extract")] + test_path
    )
    sys.path.append(testing_full_path)
