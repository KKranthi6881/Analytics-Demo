"""
Module for checking data science exposures for models.
"""

import sys
import os
import argparse
from typing import List
from dbt.cli.main import dbtRunner


def check_exposures(model_ids: List) -> None:
    """
    Check for data science exposures for each model

    Args:
        model_ids: List of model IDs to check
    """
    has_exposure = False
    dbt = dbtRunner()

    # Do a single dbt list command for all models
    models_str = " ".join(model_ids)

    # Add profile args from CI environment if they exist
    ci_profile_target = os.getenv("CI_PROFILE_TARGET", "").split()
    cli_args = [
        "list",
        "--select",
        f"{models_str}+",
        "--resource-type=exposure",
    ] + ci_profile_target

    print(f"\nChecking model(s): {models_str}")
    print(f"Running command: dbt {' '.join(cli_args)}")

    # Suppress dbt stdout
    with open(os.devnull, "w") as devnull:
        old_stdout = sys.stdout
        sys.stdout = devnull
        res = dbt.invoke(cli_args)
        sys.stdout = old_stdout

    print("\nDBT command output:")
    print(res)
    print("\nResult:")
    print(res.result)

    # Check if dbt command failed
    if not res.success:
        print(f"\nError running dbt: {res.exception}")
        raise Exception(f"dbt command failed: {res.exception}")

    exposures = res.result if res.result is not None else []

    # Check each model for exposures
    for model in model_ids:
        model = model.strip()

        model_exposures = []
        if exposures:
            model_exposures = [
                e for e in exposures if e.startswith(f"exposure:gitlab_snowflake")
            ]

        count = len(model_exposures)

        if count > 0:
            has_exposure = True
            print(f"\nFound {count} DS exposures for {model}:")
            print("----------------------------------------")
        else:
            print(f"\nNo DS exposures found for {model}")

        for exposure in model_exposures:
            print(exposure)

        print("----------------------------------------")

    if has_exposure:
        raise ValueError("Check these models before proceeding!")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("INPUT", nargs="+")
    args = parser.parse_args()

    try:
        check_exposures(args.INPUT)
    except Exception as e:
        print(f"Error running dependency check: {str(e)}")
        sys.exit(1)
