import pendulum 

from airflow.sdk import dag, task
from airflow.providers.postgres.hooks.postgres import PostgresHook

import lightgbm, xgboost

@dag(
    schedule=None, 
    start_date=pendulum.datetime(2026, 11, 1, tz="UTC"), 
    catchup=False
)

def test_supabase():
    @task 
    def ping():
        hook = PostgresHook(postgres_conn_id="supabase_db")
        print(hook.get_first("SELECT version();"))
        print("LightGBM", lightgbm.__version__)
        print("XGBoost", xgboost.__version__)

    ping()

test_supabase()


