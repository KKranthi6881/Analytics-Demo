"""
Namespace module for support instance_namespace_ping pipeline

namespace_metrics_calculation.py is responsible for uploading the following into Snowflake:
- usage ping namespace
- internal events namespace
"""

import datetime
import math
import os
import sys
from logging import basicConfig, info

from fire import Fire

from engine_factory import EngineFactory
from internal_events_namespace_metrics import InternalEventsNamespaceMetrics
from utils import Utils
from gitlabdata.orchestration_utils import execute_query_str


class NamespaceMetricsCalculation:
    """
    Handling NamespaceMetricsCalculation pipeline
    - usage ping namespace
    - internal events namespace
    """

    def __init__(
        self,
        ping_date=None,
        chunk_no=0,
        number_of_tasks=0,
        namespace_metrics_filter=None,
        metrics_type="database_namespace_metrics",
    ):
        if ping_date is not None:
            self.end_date = datetime.datetime.strptime(ping_date, "%Y-%m-%d").date()
        else:
            self.end_date = datetime.datetime.now().date()

        self.start_date_28 = self.end_date - datetime.timedelta(28)

        if namespace_metrics_filter is not None:
            self.metrics_backfill_filter = namespace_metrics_filter
        else:
            self.metrics_backfill_filter = []

        self.metrics_type = metrics_type.replace("_backfill", "")

        # chunk_no = 0 - instance_namespace_metrics back filling (no chunks)
        # chunk_no > 0 - load instance_namespace_metrics in chunks
        self.chunk_no = chunk_no
        self.number_of_tasks = number_of_tasks

        self.engine_factory = EngineFactory()
        self.utils = Utils()

        self.SQL_INSERT_PART = (
            "INSERT INTO "
            f"{self.engine_factory.schema_name}.{self.utils.config[self.metrics_type]['table_name']}"
            "(id, "
            "namespace_ultimate_parent_id, "
            "counter_value, "
            "ping_name, "
            "level, "
            "query_ran, "
            "error, "
            "ping_date, "
            "_uploaded_at) "
        )

    def get_queries(self, file_name: str) -> dict:
        """
        Load metadata from .json file from the file system
        param file_name: str
        return: dict
        """
        full_path = os.path.join(os.path.dirname(__file__), file_name)

        return self.utils.load_from_json_file(file_name=full_path)

    def get_filter(self) -> list:
        """
        getter for metrics filter
        """
        return self.metrics_backfill_filter

    @staticmethod
    def filter_metrics(filter_list: list):
        """
        Filter instance_namespace_metrics for
        processing a namespace metrics load
        """

        return (
            lambda namespace: namespace.get("time_window_query")
            and namespace.get("counter_name") in filter_list
        )

    def replace_placeholders(self, sql: str) -> str:
        """
        Replace dates placeholders with proper dates:
        Usage:
        Input: "SELECT 1 FROM TABLE WHERE created_at BETWEEN between_start_date AND between_end_date"
        Output: "SELECT 1 FROM TABLE WHERE created_at BETWEEN '2022-01-01' AND '2022-01-28'"
        """

        base_query = sql
        base_query = base_query.replace("between_end_date", f"'{str(self.end_date)}'")
        base_query = base_query.replace(
            "between_start_date", f"'{str(self.start_date_28)}'"
        )

        return base_query

    def get_prepared_values(self, query: dict) -> tuple:
        """
        Prepare variables for query
        """

        name = query.get("counter_name", "Missing Name")

        sql_raw = str(query.get("counter_query"))
        prepared_sql = self.replace_placeholders(sql_raw)

        level = query.get("level")

        return name, prepared_sql, level

    def insert_query(
        self,
        query_dict: str,
        ping_name: str,
        ping_date: str,
        ping_level: str = "namespace",
    ) -> str:
        """
        Prepare query for insert and enrich it with few more values
        """

        prepared_query = f"{self.SQL_INSERT_PART}{query_dict}"
        safe_dict = query_dict.replace("'", "\\'")
        prepared_query = prepared_query.replace(
            "FROM",
            f",'{ping_name}', '{ping_level}', '{safe_dict}', 'Success', '{ping_date}', DATE_PART(epoch_second, CURRENT_TIMESTAMP()) FROM",
            1,
        )

        return prepared_query

    @staticmethod
    def error_message(input_error: str) -> str:
        """
        Generate error message and delete characters
        Snowflake can't digest
        """

        res = input_error.replace("\n", " ").replace("'", "")

        if "[SQL:" in res:
            res = res[100 : res.index("[SQL:")]

        return res

    def error_query(
        self,
        metrics_name: str,
        metrics_level: str,
        metric_sql_select: str,
        error_text: str,
    ) -> str:
        """
        Refine and prepare data for uploading in case error occurred with
        instance_namespace_metrics query.

        This is workaround and Snowflake creates an error in case SQL contains single quote.
        This function sort it out
        """

        error_sql = metric_sql_select.replace("'", "\\'")

        error_record = (
            f"{self.SQL_INSERT_PART} "
            f"VALUES "
            f"(NULL, NULL, NULL, "
            f"'{metrics_name}', "
            f"'{metrics_level}', "
            f"'placeholder_error_sql', "
            f"'{error_text}', "
            f"'{self.end_date}', "
            f"DATE_PART(epoch_second, CURRENT_TIMESTAMP()))"
        ).replace("\\", "")

        error_record = error_record.replace("placeholder_error_sql", error_sql)

        info(f"......inserting ERROR record: {error_record}")
        return error_record

    def upload(self, query_dict: dict, conn) -> None:
        """
        Execute query and return results.
        This should be done directly in Snowflake
        """
        name, sql_select, level = self.get_prepared_values(query=query_dict)

        sql_ready = self.insert_query(
            query_dict=sql_select, ping_name=name, ping_date=self.end_date
        )

        try:
            execute_query_str(conn, sql_ready)
        except Exception as programming_error:
            error_message = self.error_message(input_error=str(programming_error))

            info(
                f"......ERROR: {type(programming_error).__name__}...."
                f"{error_message}"
            )

            insert_error_record = self.error_query(
                metrics_name=name,
                metrics_level=level,
                metric_sql_select=sql_select,
                error_text=error_message,
            )
            execute_query_str(conn, insert_error_record)

    def chunks(self, namespace_size: int) -> tuple:
        """
        Determine minimum and maximum position
        for slicing queries in chunks
        min_position is inclusive
        max_position is exclusive in determination of the chunk
        """

        # in case it is back filling, no chunks,
        # everything goes in one pass
        if self.chunk_no == 0 or self.number_of_tasks == 0:
            return 0, namespace_size

        chunk_size = math.ceil(namespace_size / self.number_of_tasks)

        max_position = chunk_size * self.chunk_no
        min_position = max_position - chunk_size

        return min_position, max_position

    def process(self, query_dict, connection) -> None:
        """
        Upload result of namespace ping to Snowflake
        """

        metric_name, metric_query, _ = self.get_prepared_values(query=query_dict)

        info(f"...Start loading metrics: {metric_name}")

        if "namespace_ultimate_parent_id" not in metric_query:
            info(f"Skipping ping {metric_name} due to lack of namespace information.")
            return

        self.upload(query_dict=query_dict, conn=connection)

        info(f"...End loading metrics: {metric_name}")

    @staticmethod
    def get_metrics_no(
        queries: dict, metrics_filter=lambda _: True, run_backfill: bool = False
    ) -> int:
        """
        Get number of metrics
        """
        if run_backfill:
            res = len([x for x in queries if metrics_filter(x)])
            info(f"BACKFILL: Will process: {res} queries")
        else:
            res = len(queries)
            info(f"REGULAR: Will process: {res} queries")
        return res

    def calculate(
        self, queries: dict, metrics_filter=lambda _: True, run_backfill: bool = False
    ) -> None:
        """
        Get the list of queries in json file format
        and execute it on Snowflake to calculate
        metrics
        """
        connection = self.engine_factory.connect()

        metrics_no = self.get_metrics_no(
            queries=queries, metrics_filter=metrics_filter, run_backfill=run_backfill
        )
        i: int = 0

        for instance_namespace_query in queries:

            if metrics_filter(instance_namespace_query):
                i += 1
                info(f"...Metrics counter: {i}/{metrics_no}")

                self.process(query_dict=instance_namespace_query, connection=connection)

        connection.close()
        self.engine_factory.dispose()

    def run(self, metrics_filter=lambda _: True, run_backfill: bool = False):
        """
        Run metrics calculation.
        Take a dictionary of the following type and run each
        query to then upload to a table in raw.
        {
            ping_name:
            {
              query_base: sql_query,
              level: namespace,
              between: true
            }
        }
        """

        info("<<<START PROCESSING>>>")

        if not run_backfill:
            info(f"number_of_tasks: {self.number_of_tasks}, chunk_no: {self.chunk_no}")
        info(f"metrics_type: {self.metrics_type}")

        if self.metrics_type == "internal_events_namespace_metrics":
            internal_events = InternalEventsNamespaceMetrics()
            internal_events.generate(is_backfill=run_backfill)

        namespace_queries = self.get_queries(
            file_name=self.utils.config[self.metrics_type]["source_file"]
        )

        start_slice, end_slice = self.chunks(namespace_size=len(namespace_queries))
        namespace_queries = namespace_queries[start_slice:end_slice]

        self.calculate(
            queries=namespace_queries,
            metrics_filter=metrics_filter,
            run_backfill=run_backfill,
        )

        info("<<<END PROCESSING>>>")

    def backfill(self):
        """
        Routine to back-filling
        data for instance_namespace_metrics ping
        """

        # pick up metrics from the parameter list
        # and only if time_window_query == False
        namespace_filter_list = self.get_filter()

        namespace_filter = self.filter_metrics(filter_list=namespace_filter_list)

        self.run(metrics_filter=namespace_filter, run_backfill=True)


if __name__ == "__main__":
    basicConfig(stream=sys.stdout, level=20)
    Fire(NamespaceMetricsCalculation)
    info("Done with namespace pings.")
