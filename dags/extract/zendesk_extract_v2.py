"""
Airflow DAG to extract Zendesk tickets and ticket_audits data from the Zendesk API.
"""

import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.contrib.operators.kubernetes_pod_operator import KubernetesPodOperator
from airflow.models.param import Param

from airflow_utils import (
    DATA_IMAGE_3_10,
    clone_and_setup_extraction_cmd,
    gitlab_defaults,
    slack_failed_task,
    gitlab_pod_env_vars,
)

from kube_secrets import (
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_LOAD_PASSWORD,
    SNOWFLAKE_LOAD_ROLE,
    SNOWFLAKE_LOAD_USER,
    SNOWFLAKE_LOAD_WAREHOUSE,
    ZENDESK_API_TOKEN,
    ZENDESK_API_URL,
    ZENDESK_API_EMAIL,
)

from kubernetes_helpers import get_affinity, get_toleration

env = os.environ.copy()
GIT_BRANCH = env["GIT_BRANCH"]
pod_env_vars = {**gitlab_pod_env_vars, **{}}

default_args = {
    "depends_on_past": False,
    "on_failure_callback": slack_failed_task,
    "owner": "airflow",
    "retry_delay": timedelta(minutes=5),
    "retries": 2,
    "sla": timedelta(hours=24),
    "sla_miss_callback": slack_failed_task,
    "description": "Extract Zendesk tickets and ticket_audits data directly from the Zendesk API",
}

params = {
    "full_refresh": Param(
        False,
        type="boolean",
        description="Whether to perform a full refresh instead of incremental extraction",
    ),
    "full_refresh_start_date": Param(
        "",
        type="string",
        description="Custom start date for full refresh in YYYY-MM-DD format (e.g., 2023-01-01). Leave empty to use default.",
    ),
    "use_saved_cursor": Param(
        True,
        type="boolean",
        description="Whether to use the saved cursor for incremental extraction. Set to false to start from the last execution date.",
    ),
}

dag = DAG(
    "el_zendesk",
    default_args=default_args,
    schedule_interval="0 3 * * *",  # Run daily at 3 AM UTC
    start_date=datetime(2025, 3, 6),
    catchup=False,
    max_active_runs=1,
    concurrency=2,
    params=params,
)

# Extract tickets command with cursor support - Fixed to handle None values
extract_tickets_command = f"""{clone_and_setup_extraction_cmd} && \\
python zendesk/src/zendesk_tickets_extract.py \\
--save_cursor=true \\
--use_saved_cursor="{{{{ params.use_saved_cursor }}}}" \\
--cursor="{{{{ (task_instance.xcom_pull(task_ids='extract_zendesk_tickets', key='return_value', dag_id='el_zendesk', include_prior_dates=True) or {{}}).get('last_cursor', '') if not params.full_refresh and params.use_saved_cursor else '' }}}}"
"""

# Extract ticket audits command with cursor support - Fixed to handle None values
extract_ticket_audits_command = f"""{clone_and_setup_extraction_cmd} && \\
python zendesk/src/zendesk_tickets_audits_extract.py \\
--save_cursor=true \\
--use_saved_cursor="{{{{ params.use_saved_cursor }}}}" \\
--cursor="{{{{ (task_instance.xcom_pull(task_ids='extract_zendesk_ticket_audits', key='return_value', dag_id='el_zendesk', include_prior_dates=True) or {{}}).get('last_cursor', '') if not params.full_refresh and params.use_saved_cursor else '' }}}}"
"""

extract_tickets_task = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE_3_10,
    task_id="extract_zendesk_tickets",
    name="extract_zendesk_tickets",
    secrets=[
        ZENDESK_API_TOKEN,
        ZENDESK_API_URL,
        ZENDESK_API_EMAIL,
        SNOWFLAKE_ACCOUNT,
        SNOWFLAKE_LOAD_ROLE,
        SNOWFLAKE_LOAD_USER,
        SNOWFLAKE_LOAD_WAREHOUSE,
        SNOWFLAKE_LOAD_PASSWORD,
    ],
    env_vars={
        **pod_env_vars,
        "EXECUTION_DATE": "{{ ds }}",
        "NEXT_EXECUTION_DATE": "{{ next_ds }}",
        "FULL_REFRESH": "{{ params.full_refresh }}",
        "FULL_REFRESH_START_DATE": "{{ params.full_refresh_start_date }}",
    },
    affinity=get_affinity("extraction_highmem"),
    tolerations=get_toleration("extraction_highmem"),
    arguments=[extract_tickets_command],
    do_xcom_push=True,
    dag=dag,
)

extract_ticket_audits_task = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE_3_10,
    task_id="extract_zendesk_ticket_audits",
    name="extract_zendesk_ticket_audits",
    secrets=[
        ZENDESK_API_TOKEN,
        ZENDESK_API_URL,
        ZENDESK_API_EMAIL,
        SNOWFLAKE_ACCOUNT,
        SNOWFLAKE_LOAD_ROLE,
        SNOWFLAKE_LOAD_USER,
        SNOWFLAKE_LOAD_WAREHOUSE,
        SNOWFLAKE_LOAD_PASSWORD,
    ],
    env_vars={
        **pod_env_vars,
        "EXECUTION_DATE": "{{ ds }}",
        "NEXT_EXECUTION_DATE": "{{ next_ds }}",
        "FULL_REFRESH": "{{ params.full_refresh }}",
        "FULL_REFRESH_START_DATE": "{{ params.full_refresh_start_date }}",
    },
    affinity=get_affinity("extraction_highmem"),
    tolerations=get_toleration("extraction_highmem"),
    arguments=[extract_ticket_audits_command],
    do_xcom_push=True,
    dag=dag,
)

extract_tickets_task
extract_ticket_audits_task
