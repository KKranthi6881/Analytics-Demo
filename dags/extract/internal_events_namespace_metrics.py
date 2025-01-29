"""
internal_events_namespace_metrics.py is responsible for orchestrating:
- Internal events namespace metrics
"""
from airflow import DAG
from airflow.operators.dummy_operator import DummyOperator
from airflow_utils import (
    generate_namespace_task,
    service_ping_dag_config,
    service_ping_default_args,
)

metrics_type = "internal_events_namespace_metrics"
config = service_ping_dag_config[metrics_type]
NUMBER_OF_TASKS = config["NUMBER_OF_TASKS"]

dag = DAG(
    config["DAG_NAME"],
    default_args=service_ping_default_args,
    concurrency=5,
    description=config["DAG_DESCRIPTION"],
    schedule_interval="0 9 * * 1",
    catchup=False,
)

dummy_start_namespace = DummyOperator(task_id=f"start_{config['task_name']}", dag=dag)

for i in range(1, NUMBER_OF_TASKS + 1):
    dummy_start_namespace >> generate_namespace_task(
        metrics_type=metrics_type,
        dag=dag,
        current_chunk=i,
        number_of_tasks=NUMBER_OF_TASKS,
    )
