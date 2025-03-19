"""
saas_usage_ping.py is responsible for orchestrating:
- usage ping combined metrics (sql + redis)
- usage ping namespace
"""

from airflow import DAG
from airflow.operators.dummy_operator import DummyOperator
from airflow_utils import (
    generate_namespace_task,
    service_ping_default_args,
)

task_name = "database-namespace-metrics-chunk"
NUMBER_OF_TASKS = 30

dag = DAG(
    "service_ping_database_namespace_metrics",
    default_args=service_ping_default_args,
    concurrency=5,
    description="This DAG calculates database_namespace_metrics",
    schedule_interval="0 7 * * 1",
    catchup=False,
)

dummy_start = DummyOperator(task_id=f"start_{task_name}", dag=dag)

for i in range(1, NUMBER_OF_TASKS + 1):
    dummy_start >> generate_namespace_task(
        dag=dag,
        metrics_type="database_namespace_metrics",
        current_chunk=i,
        number_of_tasks=NUMBER_OF_TASKS,
        task_name=task_name,
    )
