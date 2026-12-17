from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
import xgboost as xgb

from airflow.providers.postgres.hooks.postgres import PostgresHook

from src.evaluation import load_features, split, evaluate

DATA_PATH = "/opt/airflow/data/features.parquet"
MODEL_PATH = Path("/opt/airflow/models/xgb_model.json")

FEATURES = [
    'store', 'dept', 'store_type', 'store_size',
    'lag_4', 'lag_5', 'lag_8', 'lag_13', 'lag_52',
    'roll_mean_4', 'roll_mean_8', 'roll_mean_13',
    'week_of_year', 'month',
    'is_super_bowl', 'is_labor_day', 'is_thanksgiving', 'is_christmas',
    'markdown_total', 'has_markdown_data',
]
CAT_COLS = ['store', 'dept', 'store_type']
BOOL_COLS = ['is_super_bowl', 'is_labor_day', 'is_thanksgiving', 'is_christmas', 'has_markdown_data']

XGB_PARAMS = dict(
    n_estimators=800, learning_rate=0.05, max_depth=8,
    min_child_weight=50, subsample=0.8, colsample_bytree=0.8,
    tree_method='hist', enable_categorical=True, random_state=42,
)


def prepare(df):
    df = df.copy()
    for col in CAT_COLS:
        df[col] = df[col].astype('category')
    df[BOOL_COLS] = df[BOOL_COLS].astype(int)
    return df


def train_model():
    df = prepare(load_features(DATA_PATH))
    train, _ = split(df, "test")

    model = xgb.XGBRegressor(**XGB_PARAMS)
    model.fit(train[FEATURES], np.log1p(train['target']))

    MODEL_PATH.parent.mkdir(parents=True, exist_ok=True)
    model.save_model(MODEL_PATH)
    print(f"Model saved: {MODEL_PATH} | training rows: {len(train)}")


def predict_and_evaluate():
    df = prepare(load_features(DATA_PATH))
    _, test = split(df, "test")

    model = xgb.XGBRegressor()
    model.load_model(MODEL_PATH)
    pred = np.expm1(model.predict(test[FEATURES])).clip(min=0)
    baseline = test['lag_52'].fillna(test['roll_mean_4'])

    run_at = datetime.now(timezone.utc)
    predictions = pd.DataFrame({
        'store': test['store'].astype(int),
        'dept': test['dept'].astype(int),
        'date': test['date'],
        'actual': test['target'],
        'pred_xgboost': pred,
        'pred_baseline': baseline,
        'run_at': run_at,
    })

    metrics = pd.DataFrame([
        {'model': 'baseline', **evaluate(test['target'], baseline, test['is_holiday'])},
        {'model': 'xgboost', **evaluate(test['target'], pred, test['is_holiday'])},
    ])
    metrics['run_at'] = run_at
    print(metrics.round(4).to_string(index=False))

    hook = PostgresHook(postgres_conn_id="supabase_db")
    hook.run("CREATE SCHEMA IF NOT EXISTS ml;")
    engine = hook.get_sqlalchemy_engine()

    predictions.to_sql('predictions', engine, schema='ml', if_exists='replace',
                       index=False, method='multi', chunksize=5000)
    metrics.to_sql('model_metrics', engine, schema='ml', if_exists='append', index=False)
    print(f"ml.predictions: {len(predictions)} rows written")