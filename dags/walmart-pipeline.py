import pendulum

from airflow.sdk import dag, task
from airflow.providers.common.sql.operators.sql import SQLExecuteQueryOperator

from src.train import train_model, predict_and_evaluate

@dag(
    schedule=None,
    start_date=pendulum.datetime(2026, 11, 1, tz="UTC"),
    catchup=False,
    template_searchpath="/opt/airflow/sql"
)
def walmart_pipeline():
    @task
    def load_raw():
        from src.load import run
        run()

    check_raw = SQLExecuteQueryOperator(
        task_id = "check_raw",
        conn_id = "supabase_db",
        sql = "check_raw.sql",
    )

    build_staging = SQLExecuteQueryOperator(
        task_id = "build_staging",
        conn_id = "supabase_db",
        sql = "staging.sql",
    )

    build_features = SQLExecuteQueryOperator(
        task_id = "build_features",
        conn_id = "supabase_db",
        sql = "features.sql"
    )

    @task
    def export_features():
        from src.export import run
        run()

    @task(task_id="train_model")
    def run_train_model():
        train_model()
    

    @task(task_id="predict_and_evaluate")
    def run_predict_and_evaluate():
        predict_and_evaluate()

    load_raw() >> check_raw >> build_staging >> build_features >> export_features() >> run_train_model() >> run_predict_and_evaluate()
    

walmart_pipeline()