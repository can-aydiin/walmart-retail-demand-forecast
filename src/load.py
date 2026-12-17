from pathlib import Path
import pandas as pd

from sqlalchemy.types import Date
from airflow.providers.postgres.hooks.postgres import PostgresHook

RAW_DIR = Path("/opt/airflow/data/raw")

FILES = {
    "train": "train.csv",
    "stores": "stores.csv",
    'features': "features.csv",
}

def run(conn_id: str = "supabase_db") -> None:
    engine = PostgresHook(postgres_conn_id = conn_id).get_sqlalchemy_engine()

    for table, filename in FILES.items():
        df = pd.read_csv(RAW_DIR / filename)
        df.columns = df.columns.str.lower()

        dtype = {}
        if "date" in df.columns:
            df["date"] = pd.to_datetime(df["date"]).dt.date
            dtype["date"] = Date()

        df.to_sql(
            table,
            engine,
            schema="raw",
            if_exists="replace",
            index=False,
            method="multi",
            chunksize=5000,
            dtype=dtype,
        )

        print(f"raw.{table}: {len(df):,} rows loaded")