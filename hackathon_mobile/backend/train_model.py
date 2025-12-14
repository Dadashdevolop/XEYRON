import pandas as pd
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import r2_score
import joblib
from pathlib import Path
import os

ROOT = Path(__file__).resolve().parents[2]
CSV_PATH = ROOT / 'hackathon_train_set.csv'
MODEL_PATH = Path(__file__).resolve().parent / 'model.pkl'

FEATURE_COLUMNS = ['rooms_num', 'net_m2', 'building_age_years', 'floor_location']
TARGET_COLUMN = 'Price'


def main():
    if not CSV_PATH.exists():
        raise FileNotFoundError(f"Training CSV not found at {CSV_PATH}")
    df = pd.read_csv(CSV_PATH, sep=';')
    # Clean target Price: remove non-digits
    df[TARGET_COLUMN] = (
        df[TARGET_COLUMN]
        .astype(str)
        .str.replace('.', '', regex=False)
        .str.replace(' TL', '', regex=False)
        .str.strip()
    )
    df[TARGET_COLUMN] = pd.to_numeric(df[TARGET_COLUMN], errors='coerce')

    # Derive features
    def parse_rooms(s: str) -> float:
        s = str(s).strip()
        if '+' in s:
            try:
                return float(s.split('+')[0])
            except Exception:
                return float('nan')
        try:
            return float(s)
        except Exception:
            return float('nan')

    def parse_age(s: str) -> float:
        s = str(s).strip()
        if '-' in s and 'between' in s:
            try:
                a, b = s.split(' ')[0].split('-')
                return (float(a) + float(b)) / 2.0
            except Exception:
                return float('nan')
        try:
            return float(s)
        except Exception:
            return float('nan')

    df['rooms_num'] = df['Number of rooms'].map(parse_rooms)
    df['net_m2'] = pd.to_numeric(df['m² (Net)'], errors='coerce')
    df['building_age_years'] = df['Building Age'].map(parse_age)
    df['floor_location'] = df['Floor location'].astype(str).str.strip()

    df = df.dropna(subset=FEATURE_COLUMNS + [TARGET_COLUMN])

    X = df[FEATURE_COLUMNS]
    y = df[TARGET_COLUMN]

    # One-hot encode floor_location
    X = pd.get_dummies(X, columns=['floor_location'], dummy_na=True)

    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

    model = RandomForestRegressor(n_estimators=300, random_state=42)
    model.fit(X_train, y_train)

    y_pred = model.predict(X_test)
    print("R2:", r2_score(y_test, y_pred))

    # Save estimator and feature columns to align API input
    joblib.dump((model, list(X_train.columns)), MODEL_PATH)
    print(f"Model saved to {MODEL_PATH}")


if __name__ == '__main__':
    main()
