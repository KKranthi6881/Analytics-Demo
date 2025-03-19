"""
Unit to generate backfill data for namespace
Need a parameter in json ie:
Name: INTERNAL_EVENTS_NAMESPACE_BACKFILL_VAR
Content:
{"start_date": "2022-10-01",
 "end_date": "2022-10-25",
 "metrics_backfill": ['metric_x_last_28_days','some_other_metrics','3rd.metrics'] # this is passed as a list of metrics
}
"""

from airflow import DAG
from airflow.operators.dummy_operator import DummyOperator
from airflow.models import Variable
from airflow_utils import (
    generate_backfill_task,
    get_date,
    get_monday,
    get_run_dates,
    service_ping_dag_config,
    service_ping_default_args,
    namespace_metrics_base_cmd,
)

task_name = "internal-events-namespace-metrics-backfill"
BACKFILL_PARAMETERS = Variable.get(
    "INTERNAL_EVENTS_NAMESPACE_BACKFILL_VAR", deserialize_json=True, default_var=None
)

if BACKFILL_PARAMETERS:
    start_date = get_date(parameters=BACKFILL_PARAMETERS, date_param="start_date")
    start_date = get_monday(day=start_date)

    end_date = get_date(parameters=BACKFILL_PARAMETERS, date_param="end_date")
    metrics_to_backfill = BACKFILL_PARAMETERS.get("metrics_backfill")

    dag = DAG(
        "service_ping_internal_events_namespace_metrics_backfill",
        default_args=service_ping_default_args,
        schedule_interval=None,
        concurrency=2,
        description=(
            "This DAG runs on demand to do a backfill "
            "for internal_events_namespace_metrics_backfill metrics. "
            "In order to have this DAG run properly, "
            "the variable NAMESPACE_BACKFILL_VAR should be filled"
        ),
        catchup=False,
    )

    dummy_start = DummyOperator(task_id=f"start_{task_name}", dag=dag)

    for run_date in get_run_dates(start=start_date, end=end_date):
        dummy_start >> generate_backfill_task(
            dag=dag,
            metrics_type="internal_events_namespace_metrics_backfill",
            metrics_to_backfill=metrics_to_backfill,
            run_date=run_date,
            run_command=f"{namespace_metrics_base_cmd} backfill",
            task_name=task_name,
        )
