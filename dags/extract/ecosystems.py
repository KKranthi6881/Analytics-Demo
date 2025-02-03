"""
ecosystems Extract

"""
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.contrib.operators.kubernetes_pod_operator import KubernetesPodOperator
from airflow_utils import (
    DATA_IMAGE,
    clone_and_setup_extraction_cmd,
    gitlab_defaults,
    gitlab_pod_env_vars,
    slack_failed_task,
)
from kube_secrets import (
    ecosystems_API_KEY,
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_LOAD_PASSWORD,
    SNOWFLAKE_LOAD_ROLE,
    SNOWFLAKE_LOAD_USER,
    SNOWFLAKE_LOAD_WAREHOUSE,
)
from kubernetes_helpers import get_affinity, get_toleration

env = os.environ.copy()
GIT_BRANCH = env["GIT_BRANCH"]
pod_env_vars = {**gitlab_pod_env_vars, **{}}

default_args = {
    "depends_on_past": False,
    "on_failure_callback": slack_failed_task,
    "owner": "airflow",
    "retries": 2,
    "retry_delay": timedelta(minutes=1),
    "sla": timedelta(hours=24),
    "sla_miss_callback": slack_failed_task,
    "start_date": datetime(2025, 1, 10),
}

dag = DAG(
    "ecosystems_extract",
    default_args=default_args,
    schedule_interval="0 */24 * * *",
    concurrency=2,
    catchup=True,
)

events = [
    "rejected",
    "delivered",
    "failed",
    "opened",
    "clicked",
    "unsubscribed",
    "complained",
]

for e in events:
    # Note:
    # don't add a newline at the end of this because it gets added to in the K8sPodOperator arguments
    ecosystems_extract_command = (
        f"{clone_and_setup_extraction_cmd} && "
        f"python ecosystems/src/execute.py load_event_logs --event {e} --full_refresh False"
    )

    ecosystems_operator = KubernetesPodOperator(
        **gitlab_defaults,
        image=DATA_IMAGE,
        task_id=f"ecosystems-extract-{e}",
        name=f"ecosystems-extract-{e}",
        secrets=[
            SNOWFLAKE_ACCOUNT,
            SNOWFLAKE_LOAD_ROLE,
            SNOWFLAKE_LOAD_USER,
            SNOWFLAKE_LOAD_WAREHOUSE,
            SNOWFLAKE_LOAD_PASSWORD,
            ecosystems_API_KEY,
        ],
        env_vars={
            **pod_env_vars,
            "START_TIME": "{{ logical_date }}",
            "END_TIME": "{{ next_execution_date }}",
        },
        affinity=get_affinity("production"),
        tolerations=get_toleration("production"),
        arguments=[ecosystems_extract_command],
        dag=dag,
    )