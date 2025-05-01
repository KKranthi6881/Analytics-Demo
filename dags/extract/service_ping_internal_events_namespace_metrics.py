"""
internal_events_namespace_metrics.py is responsible for orchestrating:
- Internal events namespace metrics
"""

from airflow import DAG
from airflow.operators.dummy_operator import DummyOperator
from airflow_utils import (
    generate_namespace_task,
    service_ping_default_args,
)

task_name = "internal-events-namespace-metrics-chunk"
NUMBER_OF_TASKS = 30

dag = DAG(
    "service_ping_internal_events_namespace_metrics",
    default_args=service_ping_default_args,
    concurrency=5,
    description="This DAG run to calculate metrics: Internal events namespace metrics",
    schedule_interval="0 9 * * 1",
    catchup=False,
)

dummy_start = DummyOperator(task_id=f"start_{task_name}", dag=dag)

for i in range(1, NUMBER_OF_TASKS + 1):
    dummy_start >> generate_namespace_task(
        dag=dag,
        metrics_type="internal_events_namespace_metrics",
        current_chunk=i,
        number_of_tasks=NUMBER_OF_TASKS,
        task_name=task_name,
    )
