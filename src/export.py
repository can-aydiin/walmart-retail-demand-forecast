import time 
from pathlib import Path

import pandas as pd
from pandas.errors import DatabaseError

from sqlalchemy import text
from sqlalchemy.exc import OperationalError

from airflow.providers.postgres.hooks.postgres import PostgresHook


DATA_DIR = Path("/opt/airflow/data")
PARTS_DIR = DATA_DIR / "parts"
OUT = DATA_DIR / "features.parquet"
QUERY = text("SELECT * FROM features.sales_features WHERE store = :store")

def fetch_store(engine, store:int, attempts:int=3) -> pd.DataFrame:
    for attempt in range(1, attempts + 1):
        try:
            with engine.connect() as conn:
                conn.execute(text("SET statement_timeout = '10min'"))
                return pd.read_sql(QUERY, conn, params={"store": store})
        except (OperationalError, DatabaseError) as e:
            print(f"Store {store}: attempt {attempt} failed ({e})")
            if attempt == attempts:
                raise
            time.sleep(5*attempt)

def run(conn_id: str = "supabase_db") -> None:
    engine = PostgresHook(postgres_conn_id = conn_id).get_sqlalchemy_engine()
    PARTS_DIR.mkdir(parents=True, exist_ok=True)

    with engine.connect() as conn:
        stores = conn.execute(
            text("SELECT DISTINCT store FROM features.sales_features ORDER BY store")
        ).scalars().all()

    for store in stores:
        part_path = PARTS_DIR / f"store_{store:02d}.parquet"
        if part_path.exists():
            print(f"Store {store}: already installed, skipped")
            continue
        part = fetch_store(engine, store)
        part.to_parquet(part_path, index=False)
        print(f"Store {store}: {len(part):,} rows")

    df = pd.concat(
        [pd.read_parquet(PARTS_DIR / f"store_{s:02d}.parquet") for s in stores],
        ignore_index=True
    )

    df.to_parquet(OUT, index=False)

    print(f"Total {len(df):,} rows written to {OUT}")





