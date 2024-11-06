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
from airflow.models import Variable
from airflow_utils import (
    generate_backfill_task,
    get_date,
    get_run_dates,
    get_monday,
    service_ping_dag_config,
    service_ping_default_args,
)

metrics_type = "internal_events_namespace_metrics_backfill"
config = service_ping_dag_config[metrics_type]

BACKFILL_PARAMETERS = Variable.get(
    "INTERNAL_EVENTS_NAMESPACE_BACKFILL_VAR", deserialize_json=True, default_var=None
)

if BACKFILL_PARAMETERS:
    start_date = get_date(parameters=BACKFILL_PARAMETERS, date_param="start_date")
    start_date = get_monday(day=start_date)

    end_date = get_date(parameters=BACKFILL_PARAMETERS, date_param="end_date")

    dag = DAG(
        config["DAG_NAME"],
        default_args=service_ping_default_args,
        schedule_interval=None,
        concurrency=2,
        description=config["DAG_DESCRIPTION"],
        catchup=False,
    )

    for run_date in get_run_dates(start=start_date, end=end_date):
        metrics = BACKFILL_PARAMETERS.get("metrics_backfill")
        generate_backfill_task(
            metrics_type=metrics_type, metrics=metrics, run_date=run_date, attach_to_dag=dag
        )
