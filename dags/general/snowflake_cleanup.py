'''
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.contrib.operators.kubernetes_pod_operator import KubernetesPodOperator
from airflow_utils import (
    DATA_IMAGE_3_10,
    clone_repo_cmd,
    gitlab_defaults,
    slack_failed_task,
    clone_permissions_repo_command,
)
from kube_secrets import (
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_LOAD_DATABASE,
    SNOWFLAKE_LOAD_WAREHOUSE,
    SNOWFLAKE_PASSWORD,
    SNOWFLAKE_USER,
    PERMISSION_BOT_USER,
    PERMISSION_BOT_PASSWORD,
    PERMISSION_BOT_WAREHOUSE,
    PERMISSIONS_DEPLOY_TOKEN,
    PERMISSIONS_USER_NAME,
)

from kubernetes_helpers import get_affinity, get_toleration, is_local_test

# Load the env vars into a dict and set Secrets
env = os.environ.copy()
pod_env_vars = {
    "CI_PROJECT_DIR": "/analytics",
    "SNOWFLAKE_PROD_DATABASE": "PROD",
}

# Default arguments for the DAG
default_args = {
    "depends_on_past": False,
    "on_failure_callback": slack_failed_task,
    "owner": "airflow",
    "retries": 0,
    "retry_delay": timedelta(minutes=1),
    "start_date": datetime(2019, 1, 1),
    "dagrun_timeout": timedelta(hours=2),
}

# Create the DAG
dag = DAG(
    "snowflake_cleanup",
    default_args=default_args,
    schedule_interval="0 5 * * 0",
    catchup=False,
)

# Task 1
drop_clones_cmd = f"""
    {clone_repo_cmd} &&
    {clone_permissions_repo_command} &&
    analytics/orchestration/drop_snowflake_objects.py drop_databases
"""
purge_clones = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE_3_10,
    task_id="purge-clones",
    name="purge-clones",
    secrets=[
        SNOWFLAKE_USER,
        SNOWFLAKE_PASSWORD,
        SNOWFLAKE_ACCOUNT,
        SNOWFLAKE_LOAD_DATABASE,
        SNOWFLAKE_LOAD_WAREHOUSE,
        PERMISSIONS_DEPLOY_TOKEN,
        PERMISSIONS_USER_NAME,
    ],
    env_vars=pod_env_vars,
    arguments=[drop_clones_cmd],
    affinity=get_affinity("extraction"),
    tolerations=get_toleration("extraction"),
    dag=dag,
)

# Task 2
drop_dev_cmd = f"""
    {clone_repo_cmd} &&
    {clone_permissions_repo_command} &&
    analytics/orchestration/drop_snowflake_objects.py drop_stale_dev_tables
"""
purge_dev_schemas = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE_3_10,
    task_id="purge-dev-schemas",
    name="purge-dev-schemas",
    secrets=[
        SNOWFLAKE_USER,
        SNOWFLAKE_PASSWORD,
        SNOWFLAKE_ACCOUNT,
        SNOWFLAKE_LOAD_DATABASE,
        SNOWFLAKE_LOAD_WAREHOUSE,
        PERMISSIONS_DEPLOY_TOKEN,
        PERMISSIONS_USER_NAME,
    ],
    env_vars=pod_env_vars,
    arguments=[drop_dev_cmd],
    affinity=get_affinity("extraction"),
    tolerations=get_toleration("extraction"),
    dag=dag,
)

# Task 3: deprovision stale users in Snowflake
test_run_arg = "--test-run" if is_local_test() else "--no-test-run"

deprovision_users_cmd = f"""
    {clone_permissions_repo_command} &&
    python3 snowflake-permissions/snowflake_provisioning_automation/provision_users/deprovision_users.py {test_run_arg}
"""
purge_dev_schemas = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE_3_10,
    task_id="deprovision_users",
    name="deprovision_users",
    secrets=[
        PERMISSION_BOT_USER,
        PERMISSION_BOT_PASSWORD,
        SNOWFLAKE_ACCOUNT,
        PERMISSION_BOT_WAREHOUSE,
        PERMISSIONS_DEPLOY_TOKEN,
        PERMISSIONS_USER_NAME,
    ],
    env_vars=pod_env_vars,
    arguments=[deprovision_users_cmd],
    affinity=get_affinity("extraction"),
    tolerations=get_toleration("extraction"),
    dag=dag,
)
'''
