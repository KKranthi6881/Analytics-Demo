import os
import yaml
from datetime import datetime, timedelta
from airflow import DAG
from airflow.contrib.operators.kubernetes_pod_operator import KubernetesPodOperator
from airflow.operators.dummy_operator import DummyOperator
from airflow_utils import (
    DATA_IMAGE,
    clone_and_setup_extraction_cmd,
    gitlab_defaults,
    slack_failed_task,
    gitlab_pod_env_vars,
    REPO_BASE_PATH,
)
from kube_secrets import (
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_LOAD_PASSWORD,
    SNOWFLAKE_LOAD_ROLE,
    SNOWFLAKE_LOAD_USER,
    SNOWFLAKE_LOAD_WAREHOUSE,
    ZUORA_DEV_API_CLIENT_ID,
    ZUORA_DEV_API_CLIENT_SECRET,
    ZUORA_STG_API_CLIENT_ID,
    ZUORA_STG_API_CLIENT_SECRET,
)
from kubernetes_helpers import get_affinity, get_toleration

# Load the env vars into a dict and set Secrets
env = os.environ.copy()
pod_env_vars = gitlab_pod_env_vars

# Default arguments for the DAG
default_args = {
    "depends_on_past": False,
    "on_failure_callback": slack_failed_task,
    "owner": "airflow",
    "retries": 0,
    "retry_delay": timedelta(minutes=1),
    "sla": timedelta(hours=24),
    "sla_miss_callback": slack_failed_task,
    "start_date": datetime(2024, 3, 1),
    "dagrun_timeout": timedelta(hours=6),
}

# Create the DAG
dag = DAG(
    "el_zuora_dev_query_api",
    description="Multi-environment Zuora data extraction: DEV (10000796) and STG (10000719)",
    default_args=default_args,
    schedule_interval="0 3 * * *",
    concurrency=2,
    catchup=False,
)


def extract_manifest(file_path):
    with open(file_path, "r") as file:
        manifest_dict = yaml.load(file, Loader=yaml.FullLoader)
    return manifest_dict


manifest = extract_manifest(
    f"{REPO_BASE_PATH}/extract/zuora_dev_query_api/src/queries.yml"
)
tables = manifest.get("tables")

start_task = DummyOperator(task_id="start_zuora_extraction", dag=dag)

dev_parent = DummyOperator(
    task_id="extract_zuora_dev",
    doc_md="**DEV Environment**: Extracts data from Zuora Development instance (10000796)",
    dag=dag,
)

stg_parent = DummyOperator(
    task_id="extract_zuora_stg",
    doc_md="**STG Environment**: Extracts data from Zuora Staging instance (10000719)",
    dag=dag,
)

start_task >> [dev_parent, stg_parent]

for table_name in tables:
    extract_command = f"""
        {clone_and_setup_extraction_cmd} &&
            python zuora_dev_query_api/src/main.py tap zuora_dev_query_api/src/queries.yml --load_only_table {table_name}
    """
    task_identifier = f"{table_name.replace('_', '-')}"

    # DEV environment 10000796
    dev_env_vars = {**pod_env_vars, "instance": "10000796"}
    zuora_dev_data_query_extract = KubernetesPodOperator(
        **gitlab_defaults,
        image=DATA_IMAGE,
        task_id=f"dev-{task_identifier}",
        name=f"dev-{task_identifier}",
        secrets=[
            SNOWFLAKE_ACCOUNT,
            SNOWFLAKE_LOAD_ROLE,
            SNOWFLAKE_LOAD_USER,
            SNOWFLAKE_LOAD_WAREHOUSE,
            SNOWFLAKE_LOAD_PASSWORD,
            ZUORA_DEV_API_CLIENT_ID,
            ZUORA_DEV_API_CLIENT_SECRET,
        ],
        env_vars=dev_env_vars,
        affinity=get_affinity("extraction"),
        tolerations=get_toleration("extraction"),
        arguments=[extract_command],
        dag=dag,
    )

    # STG environment 10000719
    stg_env_vars = {**pod_env_vars, "instance": "10000719"}
    zuora_stg_data_query_extract = KubernetesPodOperator(
        **gitlab_defaults,
        image=DATA_IMAGE,
        task_id=f"stg-{task_identifier}",
        name=f"stg-{task_identifier}",
        secrets=[
            SNOWFLAKE_ACCOUNT,
            SNOWFLAKE_LOAD_ROLE,
            SNOWFLAKE_LOAD_USER,
            SNOWFLAKE_LOAD_WAREHOUSE,
            SNOWFLAKE_LOAD_PASSWORD,
            ZUORA_STG_API_CLIENT_ID,
            ZUORA_STG_API_CLIENT_SECRET,
        ],
        env_vars=stg_env_vars,
        affinity=get_affinity("extraction"),
        tolerations=get_toleration("extraction"),
        arguments=[extract_command],
        dag=dag,
    )

    dev_parent >> zuora_dev_data_query_extract
    stg_parent >> zuora_stg_data_query_extract
