import logging
import os
import sys
import json
from os import environ as env
from reduce_file_size import (
    reduce_manifest_file,
    save_json_file,
    load_json_file,
    get_file_size,
)

from gitlabdata.orchestration_utils import (
    snowflake_engine_factory,
    snowflake_stage_load_copy_remove,
)

COLUMN_LIMIT_SIZE_SNOWFLAKE_MB = (
    14  # actually, it is 16MB, but to avoid corner case should put 14
)


def get_file_name(config_name):
    if config_name == "freshness":
        return "target/sources.json"
    elif config_name == "manifest":
        return "target/manifest.json"
    elif config_name == "manifest_reduce":
        return "target/manifest.json"
    elif config_name == "gdpr_logs":
        return "gdpr_run_logs"
    else:
        return "target/run_results.json"


def parse_log_data(log_file_path: str):
    """
        Function to parse the json lines log output into something more manageable for the stage function
    :param log_file_name: File name to read
    :param output_json_name: File name to write json
    :return:
    """
    for log_file_name in os.listdir(log_file_path):
        if ".log" in log_file_name:
            full_file_name = os.path.join(log_file_path, log_file_name)
            with open(full_file_name, "r") as file:
                log_data = file.readlines()

            parsed_data = [json.loads(line) for line in log_data]
            logging.info(
                f"Writing {full_file_name} to {full_file_name.replace('.log', '.json')}"
            )
            with open(
                full_file_name.replace(".log", ".json"), "w", encoding="utf-8"
            ) as f:
                json.dump(parsed_data, f, ensure_ascii=False, indent=4)


def get_table_name(config_name, snowflake_database):
    if config_name == "freshness":
        return f'"{snowflake_database}".dbt.sources'  # rename to source_freshness
    elif config_name == "source_tests":
        return f'"{snowflake_database}".dbt.source_tests_run_results'
    elif config_name == "snapshots":
        return f'"{snowflake_database}".dbt.snapshots_run_results'
    elif config_name == "test":
        return f'"{snowflake_database}".dbt.test_run_results'
    elif config_name == "manifest":
        return f'"{snowflake_database}".dbt.manifest'
    elif config_name == "manifest_reduce":
        return f'"{snowflake_database}".dbt.manifest'
    elif config_name == "gdpr_logs":
        return f'"{snowflake_database}".dbt.gdpr_logs'
    else:
        return f'"{snowflake_database}".dbt.run_results'


if __name__ == "__main__":
    config_name = sys.argv[1]
    file_name = get_file_name(config_name)
    config_dict = env.copy()

    snowflake_database = config_dict["SNOWFLAKE_LOAD_DATABASE"].upper()
    snowflake_engine = snowflake_engine_factory(config_dict, "LOADER")

    if os.path.exists(file_name):
        """
        Add a IF condition for the following reason:
        if this module is called from DBT
        config_name = "manifest_reduce" and will shrink,
        if exceed size of 16MB.
        Otherwise, will just be uploaded.
        "manifest" and "manifest_reduce" are separated
        to prevent shrink of manifest.json we are using for production documentation.
        """
        logging.info(
            f"manifest file {file_name} size is {get_file_size(file_to_measure=file_name)} MB"
        )
        if (config_name == "manifest_reduce") and get_file_size(
            file_to_measure=file_name
        ) >= COLUMN_LIMIT_SIZE_SNOWFLAKE_MB:
            logging.info(
                f"manifest file {file_name} "
                f"is bigger than "
                f"{COLUMN_LIMIT_SIZE_SNOWFLAKE_MB}, "
                f"should be reduced."
            )
            # Create separate reduced file instead of overwriting as we need to share the original manifest content to Atlan's GCP bucket
            reduced_file_name = "target/manifest_reduced.json"
            raw_json = load_json_file(source_file=file_name)
            reduced_json = reduce_manifest_file(raw_json=raw_json)
            save_json_file(reduced_json=reduced_json, target_file=reduced_file_name)

            file_name = reduced_file_name

            logging.info(f"manifest file {file_name} reduced successfully.")

        if config_name == "gdpr_logs":
            parse_log_data(file_name)
            # Loop through files in folder (logs come out of the process pre-split)
            for f in os.listdir(file_name):
                if ".json" in f:
                    logging.info(f"Processing {f}")
                    snowflake_stage_load_copy_remove(
                        os.path.join(file_name, f),
                        f"{snowflake_database}.dbt.dbt_load",
                        get_table_name(config_name, snowflake_database),
                        snowflake_engine,
                    )

            # end immediately after loading files so the next stage_copy_remove isn't run again for gdpr logs.
            exit(0)

        snowflake_stage_load_copy_remove(
            file_name,
            f"{snowflake_database}.dbt.dbt_load",
            get_table_name(config_name, snowflake_database),
            snowflake_engine,
        )
    else:
        logging.error(
            f"Dbt File {file_name} is missing. Check if dbt run completed successfully"
        )
