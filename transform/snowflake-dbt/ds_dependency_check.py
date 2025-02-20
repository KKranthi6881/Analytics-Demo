"""
Module for checking data science exposures for models.
"""

import sys
import os
import argparse
from typing import List
from dbt.cli.main import dbtRunner


def get_exposures_for_model(dbt: dbtRunner, model: str) -> List[str]:
    """Get exposures for a single model"""
    # Get CI profile target if set
    ci_profile_target = os.getenv("CI_PROFILE_TARGET", "").split()
    cli_args = [
        "list",
        "--select",
        f"{model}+",
        "--resource-type=exposure",
    ] + ci_profile_target

    with open(os.devnull, "w") as devnull:
        old_stdout = sys.stdout
        sys.stdout = devnull
        res = dbt.invoke(cli_args)
        sys.stdout = old_stdout

    return res.result if res.result is not None else []


def check_exposures(model_ids: List) -> None:
    """
    Check for data science exposures for each model

    Args:
        model_ids: List of model IDs to check
    """
    has_exposure = False
    dbt = dbtRunner()

    # Clean model names
    cleaned_models = []
    for model in model_ids:
        cleaned_models.extend(
            name.strip() for name in model.split("\n") if name.strip()
        )

    print(f"\nChecking model(s): {', '.join(cleaned_models)}")

    # Check each model for exposures
    for model in cleaned_models:
        exposures = get_exposures_for_model(dbt, model)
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
        sys.exit(1)
