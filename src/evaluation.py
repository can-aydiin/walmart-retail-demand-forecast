import numpy as np
import pandas as pd

TRAIN_START = "2010-02-05"

FOLDS = {
    "fold_1": ("2011-10-07", "2011-11-04", "2012-01-27"),
    "fold_2": ("2012-01-06", "2012-02-03", "2012-04-27"),
    "fold_3": ("2012-04-06", "2012-05-04", "2012-07-27"),
    "test":   ("2012-07-06", "2012-08-03", "2012-10-26"),
}


def load_features(path: str) -> pd.DataFrame:

    df = pd.read_parquet(path)
    df['date'] = pd.to_datetime(df['date'])
    return df[df['in_series'] & df['lag_4'].notna()].reset_index(drop=True)


def split(df: pd.DataFrame, fold: str):

    train_end, valid_start, valid_end = FOLDS[fold]
    train = df[(df['date'] >= TRAIN_START) & (df['date'] <= train_end)]
    valid = df[(df['date'] >= valid_start) & (df['date'] <= valid_end)]
    # Zaman kuralı: eğitim ile doğrulama arasında en az 4 hafta olmalı.
    assert train['date'].max() + pd.Timedelta(weeks=4) <= valid['date'].min()
    return train, valid


def evaluate(y, pred, is_holiday) -> dict:

    y, pred = np.array(y, float), np.asanyarray(pred, float)
    w = np.where(np.asarray(is_holiday, bool), 5, 1)
    err = pred - y

    return {
        "wape": np.abs(err).sum() / np.abs(y).sum(),
        "wmae": (w * np.abs(err)).sum() / w.sum(),
        "bias": err.sum() / np.abs(y).sum(),
        "mae": np.abs(err).mean(),
        "rmse": np.sqrt((err ** 2).mean())
    }

