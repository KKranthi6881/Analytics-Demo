"""
saas_usage_ping.py is responsible for orchestrating:
- usage ping combined metrics (sql + redis)
- usage ping namespace
"""
from airflow import DAG
from airflow.contrib.operators.kubernetes_pod_operator import KubernetesPodOperator
from airflow.operators.dummy_operator import DummyOperator
from airflow_utils import (
    DATA_IMAGE,
    clone_repo_cmd,
    gitlab_defaults,
    gitlab_pod_env_vars,
    slack_failed_task,
    service_ping_default_args,
    default_pod_env_vars,
    service_ping_dag_secrets,
    service_ping_dag_config,
)

from kubernetes_helpers import get_affinity, get_toleration

config = service_ping_dag_config["saas_usage_ping"]
NUMBER_OF_TASKS = config["NUMBER_OF_TASKS"]

# tomorrow_ds -  the day after the execution date as YYYY-MM-DD
# ds - the execution date as YYYY-MM-DD
pod_env_vars = default_pod_env_vars
pod_env_vars = {**gitlab_pod_env_vars, **pod_env_vars}

secrets = service_ping_dag_secrets

# Default arguments for the DAG
default_args = service_ping_default_args

DAG_DESCRIPTION = config["DAG_DESCRIPTION"]

# Create the DAG
#  Monday at 0700 UTC
dag = DAG(
    config["DAG_NAME"],
    default_args=default_args,
    concurrency=5,
    description=DAG_DESCRIPTION,
    schedule_interval="0 7 * * 1",
    catchup=False,
)

# Instance Level Usage Ping
instance_combined_metrics_cmd = f"""
    {clone_repo_cmd} &&
    cd analytics/extract/saas_usage_ping/ &&
    python3 transform_postgres_to_snowflake.py &&
    python3 usage_ping.py saas_instance_combined_metrics
"""

instance_combined_metrics_ping = KubernetesPodOperator(
    **gitlab_defaults,
    image=DATA_IMAGE,
    task_id=config['task_name_usage_ping'],
    name=config['task_name_usage_ping'],
    secrets=secrets,
    env_vars=pod_env_vars,
    arguments=[instance_combined_metrics_cmd],
    affinity=get_affinity(config["affinity"]["usage_ping"]),
    tolerations=get_toleration(config["toleration"]["usage_ping"]),
    dag=dag,
)

dummy_start_namespace = DummyOperator(task_id=f"start_{config['task_name_namespace']}", dag=dag)


def get_task_name(current_chunk: int, number_of_tasks: int) -> str:
    """
    Generate task name
    """

    return f"{config['task_name_namespace']}-{current_chunk:02}-{number_of_tasks:02}"


def generate_command(chunk_no: int, number_of_tasks: int):
    """
    Generate command to run instance_namespace_metrics (per chunk)
    """
    # Namespace, Group, Project, User Level Usage Ping
    return f"""
        {clone_repo_cmd} &&
        {config["run_command"]} --ping_date=$RUN_DATE --chunk_no={chunk_no} --number_of_tasks={number_of_tasks}
    """


def generate_namespace_task(
    current_chunk: int, number_of_tasks: int
) -> KubernetesPodOperator:
    """
    Generate tasks for namespace
    """
    task_id = task_name = get_task_name(
        current_chunk=current_chunk, number_of_tasks=number_of_tasks
    )

    namespace_command = generate_command(
        chunk_no=current_chunk, number_of_tasks=number_of_tasks
    )

    return KubernetesPodOperator(
        **gitlab_defaults,
        image=DATA_IMAGE,
        task_id=task_id,
        name=task_name,
        secrets=secrets,
        env_vars=pod_env_vars,
        arguments=[namespace_command],
        dag=dag,
        retries=2,
        affinity=get_affinity(config["affinity"]),
        tolerations=get_toleration(config["toleration"]),
    )


[instance_combined_metrics_ping]


for i in range(1, NUMBER_OF_TASKS + 1):
    dummy_start_namespace >> generate_namespace_task(
        current_chunk=i, number_of_tasks=NUMBER_OF_TASKS
    )
