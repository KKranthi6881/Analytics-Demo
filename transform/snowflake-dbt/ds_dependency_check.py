"""
Module for checking dbt model dependencies and data science exposures
for a list of provided models.
"""

import sys
import argparse
import logging
from typing import List

import pandas as pd
from dbt.cli.main import dbtRunner, dbtRunnerResult

# Set logging defaults
logging.basicConfig(stream=sys.stdout, level=20)

ENCODING = "utf-8"

class DbtDependencyCheck:
    """
    Class for checking dbt model and exposure dependencies
    """
    
    def __init__(self):
        self.dbt = dbtRunner()

    def get_dependencies(self, model: str, resource_type: str) -> tuple:
        """Get dependencies for a specific model and resource type"""
        cli_args = ["list", "--select", f"{model}+", f"--resource-type={resource_type}"]
        res: dbtRunnerResult = self.dbt.invoke(cli_args)
        
        print(res)
        
        dependencies = res.result if res.result is not None else []
        count = len(dependencies)
        
        return dependencies, count

    def check_model_dependencies(self, model_ids: List) -> None:
        """
        Check for dbt model and exposure dependencies for each model
        
        Args:
            model_ids: List of model IDs to check
        """
        has_exposure = False
        model_results = []
        
        for model in model_ids:
            model = model.strip()
            logging.info(f"\nChecking dependencies for model {model}")
            
            # Get model dependencies
            model_deps, model_count = self.get_dependencies(model, "model")
            
            # Get exposure dependencies
            exposure_deps, exposure_count = self.get_dependencies(model, "exposure")
            
            if exposure_count > 0:
                has_exposure = True
                logging.info(f"Found {exposure_count} DS exposures:")
                for exposure in exposure_deps:
                    logging.info(f"- {exposure}")
            else:
                logging.info("No DS exposures found")
                
            logging.info(f"Found {model_count} model dependencies")
            
            # Append results for CSV
            model_results.append({
                "model_name": model,
                "dbt_model_dependencies": model_deps,
                "dbt_model_dependencies_count": model_count,
                "ds_exposure_dependencies": exposure_deps,
                "ds_exposure_dependencies_count": exposure_count
            })
        
        # Create and save results DataFrame
        results_df = pd.DataFrame(model_results)
        results_df.to_csv("models_with_dependencies.csv", index=False, encoding=ENCODING)
        logging.info("\nSaved detailed results to models_with_dependencies.csv")
        
        if has_exposure:
            raise ValueError("Check these models before proceeding!")
        else:
            logging.info("\nNo DS exposures found for all the checked models")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("INPUT", nargs="+")
    args = parser.parse_args()

    dependency_checker = DbtDependencyCheck()
    dependency_checker.check_model_dependencies(args.INPUT)