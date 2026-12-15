# Retail Demand Forecasting Pipeline

An end-to-end machine learning pipeline that forecasts **weekly sales 4 weeks ahead** for every store-department pair of a retail chain (3,331 time series). Raw CSVs are loaded, validated, and turned into leak-free features inside PostgreSQL. Apache Airflow orchestrates every step from data load to model training and prediction, and the results are written back to the database.

The goal is the kind of forecast a retailer uses for inventory and replenishment planning: accurate at the store-department level, reproducible with one command, and honest about how it was validated.

---

## Key Points

- **Fully orchestrated pipeline:** A single Airflow DAG covers ingestion, data quality checks, feature engineering, export, training, and prediction (7 tasks).
- **SQL-first feature engineering:** Lags and rolling means are built with PostgreSQL window functions on a complete weekly grid, so missing weeks never shift a lag silently.
- **Leakage-safe by design:** Every feature is lagged by at least 4 weeks (the forecast horizon), including macroeconomic variables.
- **Time-based validation:** 3 rolling validation folds plus a held-out test period, each separated from training by a 4-week gap.
- **Measured against a baseline:** XGBoost reduces error (WAPE) by about **23%** compared to a seasonal-naive forecast on the test period.
- **Data quality gates:** Validation SQL raises an exception and stops the DAG if row counts, keys, or references are wrong.

---

## Results

### Test period (Aug 3 – Oct 26, 2012, 13 weeks)

| Model | WAPE | MAE | RMSE | Bias |
|---|---|---|---|---|
| Seasonal naive (baseline) | 10.73% | 1,629.8 | 3,556.9 | −1.52% |
| LightGBM | 8.87% | 1,347.2 | 2,914.9 | −0.97% |
| **XGBoost (selected)** | **8.30%** | **1,260.8** | **2,712.6** | **−0.51%** |
| LightGBM + XGBoost + baseline | 8.43% | 1,281.5 | 2,761.9 | −1.00% |

The test period contains only one holiday week (Labor Day), so WMAE is reported for the validation folds, where holiday weighting matters most.

### Validation (3 time-based folds)

WAPE per fold:

| Model | fold_1<br>(Nov 2011 – Jan 2012) | fold_2<br>(Feb – Apr 2012) | fold_3<br>(May – Jul 2012) |
|---|---|---|---|
| Seasonal naive (baseline) | 11.98% | 12.54% | 10.75% |
| LightGBM | 13.20% | 10.57% | 9.05% |
| XGBoost | 12.81% | **9.98%** | 8.63% |
| LightGBM + XGBoost | 12.51% | 10.08% | 8.65% |
| LightGBM + XGBoost + baseline | **11.03%** | 10.01% | **8.33%** |

Mean over the 3 folds:

| Model | WAPE | WMAE | MAE | RMSE | Bias |
|---|---|---|---|---|---|
| Seasonal naive (baseline) | 11.76% | 1,859.1 | 1,814.0 | 4,062.2 | −2.53% |
| LightGBM | 10.94% | 1,822.6 | 1,695.8 | 4,303.0 | −0.04% |
| XGBoost | 10.47% | 1,737.7 | 1,623.6 | 4,051.1 | +0.73% |
| LightGBM + XGBoost | 10.41% | 1,731.1 | 1,613.9 | 4,039.4 | +0.34% |
| LightGBM + XGBoost + baseline | **9.79%** | **1,602.1** | **1,514.3** | **3,617.7** | −0.61% |

**Takeaways**

- XGBoost outperformed LightGBM in all four evaluation periods (3 folds + test) and was selected for the pipeline.
- In the holiday-season fold (fold_1), both LightGBM and XGBoost underperformed the baseline. The training window contains only one prior holiday season, while the baseline copies last year's peak directly. Only the 3-model average beat the baseline there.
- The 3-model average had the best mean validation score, driven mostly by fold_1, but it did not improve on XGBoost in the holiday-free test period. A single model was kept for simplicity.
- In fold_3 WMAE equals MAE because the period contains no holiday weeks (all weights are 1).

---

## Tech Stack & Design Decisions

| Technology | Where it is used | Why |
|---|---|---|
| **Apache Airflow 3.3.1** | Orchestrates the 7-task DAG (`walmart_pipeline`) | Explicit task dependencies, retries, logs, and the ability to re-run a single failed step |
| **CeleryExecutor + Redis** | Airflow task execution | Default production-style setup from the official Airflow Docker Compose |
| **Docker / Docker Compose** | Runs Airflow, its metadata DB, Redis, and JupyterLab | One reproducible environment for the pipeline and the notebooks |
| **Custom Airflow image** | `Dockerfile` extends `apache/airflow:3.3.1` | Adds ML libraries and `libgomp1` (needed by LightGBM/XGBoost) |
| **PostgreSQL (Supabase)** | Stores data in `raw`, `staging`, `features`, `ml` schemas | Managed Postgres; schemas separate each stage of the pipeline |
| **Supabase Session Pooler** | Connection from Airflow to the database | Works over IPv4 (the direct connection requires IPv6) |
| **SQL (window functions)** | `staging.sql`, `features.sql` | Lags and rolling means computed next to the data, with one definition used everywhere |
| **pandas + SQLAlchemy** | Loading CSVs (`to_sql`) and reading features | Simple bulk load and extraction |
| **Apache Parquet (pyarrow)** | Feature export to `data/features.parquet` | Columnar, typed, and much smaller and faster to read than CSV |
| **XGBoost** | Final model in the pipeline | Best accuracy in every validation fold and on the test set |
| **LightGBM** | Comparison model in the notebooks | Strong gradient-boosting benchmark |
| **JupyterLab** | Experiments in `notebooks/`, run inside the Docker image | Same library versions as the pipeline |

### Modeling decisions

| Decision | Reason |
|---|---|
| Target transformed with `log1p`, predictions back-transformed with `expm1` and clipped at 0 | Weekly sales range from tens to hundreds of thousands of dollars; the log scale makes the model learn relative changes instead of being dominated by the largest series |
| All features lagged ≥ 4 weeks | Only information available at forecast time is used |
| Full 143-week grid per series | Gaps inside a series become explicit zero-sales weeks, so `LAG` and rolling windows always refer to the correct week |
| Store, department, and store type as categorical features | IDs are labels, not ordered numbers |
| WAPE as the primary metric | Scale-independent across series and easy to interpret as a percentage of total sales |
| WMAE (holiday weeks × 5) reported as well | Matches the original competition metric and penalizes holiday errors |
| Seasonal-naive baseline (`lag_52`, fallback `roll_mean_4`) | A model is only useful if it beats "same week last year" |

---

## System Architecture

```mermaid
flowchart LR
    A[Kaggle CSVs<br/>train, stores, features] --> B[load_raw<br/>raw schema]
    B --> C[check_raw<br/>data quality gate]
    C --> D[build_staging<br/>weekly grid + cleaning]
    D --> E[build_features<br/>lags, rolling means, calendar]
    E --> F[export_features<br/>Parquet]
    F --> G[train_model<br/>XGBoost]
    G --> H[predict_and_evaluate<br/>ml schema]
```

| Task | What it does |
|---|---|
| `load_raw` | Loads `train.csv`, `stores.csv`, `features.csv` into the `raw` schema |
| `check_raw` | Verifies row counts, duplicates, null keys, and referential integrity; fails the DAG on any violation |
| `build_staging` | Builds `staging.sales_weekly`: one row per store-department-week over 143 weeks, in-series gaps filled with 0, negative sales clipped to 0, store and economic data joined |
| `build_features` | Builds `features.sales_features`: `lag_4/5/8/13/52`, `roll_mean_4/8/13`, week of year, month, holiday flags, markdown totals, and 4-week-lagged macro variables |
| `export_features` | Downloads the feature table store by store (with retries and resume) and writes `data/features.parquet` |
| `train_model` | Trains XGBoost on all data before the test period and saves `models/xgb_model.json` |
| `predict_and_evaluate` | Predicts the test period, computes baseline and model metrics, writes `ml.predictions` (replaced each run) and appends to `ml.model_metrics` |

### Validation scheme

| Split | Train until | Validation / test period |
|---|---|---|
| fold_1 | 2011-10-07 | 2011-11-04 → 2012-01-27 |
| fold_2 | 2012-01-06 | 2012-02-03 → 2012-04-27 |
| fold_3 | 2012-04-06 | 2012-05-04 → 2012-07-27 |
| test | 2012-07-06 | 2012-08-03 → 2012-10-26 |

Training always starts on 2010-02-05. The 4-week gap between training end and evaluation start mirrors the forecast horizon.

---

## Data

[Walmart Recruiting – Store Sales Forecasting](https://www.kaggle.com/c/walmart-recruiting-store-sales-forecasting) (Kaggle): 45 stores, 421,570 weekly sales records, Feb 2010 – Oct 2012.

> **Note:** The competition rules do not allow redistributing the data. **No data files or trained models are included in this repository.** Download the CSVs from Kaggle and place them as described below.

---

## Getting Started

### Prerequisites

- Docker Desktop (allocate at least 4 GB of memory)
- A Supabase project (or any PostgreSQL 14+ database)
- A Kaggle account to download the data

### 1. Clone the repository

```bash
git clone https://github.com/can-aydiin/walmart-retail-demand-forecast.git
cd walmart-retail-demand-forecast
```

### 2. Add the data

Download `train.csv`, `stores.csv`, and `features.csv` from the competition page and place them here:

```
data/raw/train.csv
data/raw/stores.csv
data/raw/features.csv
```

### 3. Configure environment variables

```bash
cp .env.example .env
```

`.env.example`:

```env
# Airflow container user (Linux: output of `id -u`; Windows/macOS: 50000)
AIRFLOW_UID=50000

# Supabase connection (Session Pooler URI, from Project Settings → Database)
AIRFLOW_CONN_SUPABASE_DB=postgresql://postgres.[project-ref]:[password]@[pooler-host]:5432/postgres?sslmode=require

# Encryption key for Airflow connections
FERNET_KEY=[generated-key]
```

Generate a Fernet key:

```bash
docker run --rm apache/airflow:3.3.1 python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
```

### 4. Build and start Airflow

```bash
docker compose build
docker compose up airflow-init
docker compose up -d
```

Open the Airflow UI at http://localhost:8080 (default credentials: `airflow / airflow`).

### 5. Run the pipeline

Trigger `walmart_pipeline` from the UI, or from the command line:

```bash
docker compose run --rm airflow-worker airflow dags trigger walmart_pipeline
```

To test a single task without a full run:

```bash
docker compose run --rm airflow-worker airflow tasks test walmart_pipeline train_model
```

### 6. Inspect the results

```sql
-- Latest metrics
SELECT model, wape, wmae, mae, rmse, bias, run_at
FROM ml.model_metrics
ORDER BY run_at DESC
LIMIT 2;

-- Forecasts for one store-department
SELECT date, actual, pred_xgboost, pred_baseline
FROM ml.predictions
WHERE store = 1 AND dept = 1
ORDER BY date;
```

### 7. (Optional) Run the notebooks

```bash
docker compose run --rm -p 8888:8888 airflow-worker bash -c \
  "jupyter lab --ip 0.0.0.0 --port 8888 --no-browser --notebook-dir /opt/airflow/notebooks"
```

---

## Project Structure

```
.
├── dags/
│   └── walmart_pipeline.py   # Airflow DAG: 7 tasks from load to prediction
├── sql/
│   ├── check_raw.sql           # Data quality checks (RAISE EXCEPTION on failure)
│   ├── staging.sql             # Weekly grid, cleaning, joins → staging.sales_weekly
│   └── features.sql            # Lags, rolling means, calendar → features.sales_features
├── src/
│   ├── load.py                 # CSV → raw schema
│   ├── export.py               # Chunked, resumable export to Parquet
│   ├── evaluation.py           # Feature loading, time-based splits, metrics
│   └── train.py                # Training, prediction, writing results to the ml schema
├── notebooks/
│   ├── 01_baseline.ipynb       # Seasonal-naive baseline
│   └── 02_models.ipynb         # LightGBM and XGBoost experiments
├── data/                       # Not tracked: raw CSVs and features.parquet
├── models/                     # Not tracked: trained model files
├── Dockerfile                  # Airflow image with ML dependencies
├── docker-compose.yaml         # Airflow, Redis, metadata DB, volumes
├── requirements.txt
├── .env.example
└── README.md
```

---

## Limitations

- No hyperparameter tuning was performed; parameters were chosen once and kept fixed.
- The test period (Aug – Oct 2012) contains no Thanksgiving or Christmas week, so holiday performance is measured only in the validation folds.
- Predictions cover the historical test period (backtest); producing forecasts for future weeks requires extending the weekly grid.
- The database runs in a remote region, so loading and exporting are the slowest steps of the DAG.
