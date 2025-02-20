"""
Module for checking data science exposures for models.
"""

import sys
import os
import argparse
import logging
from typing import List

import dbt.cli.main

# Set logging defaults
logging.basicConfig(stream=sys.stdout, level=20)


class DbtDependencyCheck:
    """
    Class for checking data science exposure dependencies
    """

    def __init__(self):
        self.dbt = dbt.cli.main.dbtRunner()

    def check_exposures(self, model_ids: List) -> None:
        """
        Check for data science exposures for each model

        Args:
            model_ids: List of model IDs to check
        """
        has_exposure = False

        # Do a single dbt list command for all models
        models_str = " ".join(model_ids)

        # Default to local dbt settings unless CI_PROFILE_TARGET is set
        if os.getenv("CI_PROFILE_TARGET"):
            cli_args = [
                "list",
                "--select",
                f"{models_str}+",
                "--resource-type=exposure",
                "--profiles-dir",
                "profile",
                "--target",
                "ci",
            ]
        else:
            cli_args = [
                "list",
                "--select",
                f"{models_str}+",
                "--resource-type=exposure",
            ]

        # tmpstdout = sys.stdout
        # sys.stdout = None
        res = self.dbt.invoke(cli_args)
        # sys.stdout = tmpstdout

        print("\nDBT command output:")
        print(res)
        print("\nResult:")
        print(res.result)

        exposures = res.result if res.result is not None else []

        # Check each model for exposures
        for model in model_ids:
            model = model.strip()

            count = len(exposures)

            if count > 0:
                has_exposure = True
                print(f"Found {count} DS exposures for {model}:")
                print("----------------------------------------")

            else:
                print(f"No DS exposures found for {model}")

            for exposure in exposures:
                print(exposure)

            print("----------------------------------------")

        if has_exposure:
            raise ValueError("Check these models before proceeding!")
        else:
            print("No DS exposures found for all the checked models")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("INPUT", nargs="+")
    args = parser.parse_args()

    try:
        dependency_checker = DbtDependencyCheck()
        dependency_checker.check_exposures(args.INPUT)
    except Exception as e:
        print(f"Error running dependency check: {str(e)}")
        sys.exit(1)
