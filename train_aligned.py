import pandas as pd
import numpy as np
from catboost import CatBoostRegressor
from sklearn.model_selection import StratifiedKFold
from sklearn.metrics import mean_absolute_percentage_error, r2_score, mean_squared_error
from sklearn.neighbors import KNeighborsRegressor
from sklearn.preprocessing import RobustScaler
import warnings
import time

warnings.filterwarnings('ignore')

print("\n" + "="*70)
print("🚀 V16.0 'ORIGIN' | ORİJİNAL VERİYLE OPTİMİZE EDİLMİŞ EĞİTİM")
print("="*70)

start_time = time.time()

# ==========================================
# 1. VERİ YÜKLEME
# ==========================================
# Lütfen dosya adının doğru olduğundan emin ol
TRAIN_PATH = 'hackathon_train_set.csv'
print(f"📂 Veri Yükleniyor: {TRAIN_PATH}")
df = pd.read_csv(TRAIN_PATH, sep=';')

# ==========================================
# 2. HAM VERİ DÖNÜŞÜMÜ (TRANSFORMER)
# ==========================================
print("🔄 Ham veri V16 formatına dönüştürülüyor...")

def transform_raw_data(df):
    df = df.copy()
    
    # A. FİYAT TEMİZLİĞİ
    def clean_price(val):
        if pd.isna(val): return np.nan
        try: return float(val)
        except: return float(str(val).replace('.', '').replace(' TL', '').strip())
    df['Price_Cleaned'] = df['Price'].apply(clean_price)
    
    # B. ODA VE SALON SAYISI
    def parse_rooms(val):
        val = str(val).lower()
        if 'studio' in val or 'stüdyo' in val: return 1.0, 0.0
        if 'more' in val: return 10.0, 0.0
        try:
            if '+' in val:
                parts = val.split('+')
                return float(parts[0]), float(parts[1])
            return float(val), 0.0
        except: return np.nan, np.nan
    parsed = df['Number of rooms'].apply(parse_rooms)
    df['Room_Count'] = parsed.apply(lambda x: x[0])
    df['Salon_Count'] = parsed.apply(lambda x: x[1])

    # C. BİNA YAŞI
    age_map = {
        '0': 0, '1': 1, '2': 2, '3': 3, '4': 4,
        '5-10 between': 7.5, '11-15 between': 13,
        '16-20 between': 18, '21-25 between': 23,
        '26-30 between': 28, '31  and more than': 35
    }
    df['Building_Age_Num'] = df['Building Age'].map(age_map)

    # D. KAT BİLGİSİ
    def clean_floor(val):
        val = str(val).lower()
        if any(x in val for x in ['garden', 'bahçe', 'entrance', 'giriş', 'ground', 'zemin', 'yüksek']): return 0
        if 'kot 1' in val or 'bodrum' in val: return -1
        if 'kot 2' in val: return -2
        if 'kot 3' in val: return -3
        try: return float(val)
        except: return np.nan 
    df['Floor_Location_Clean'] = df['Floor location'].apply(clean_floor)
    
    # E. TARİH (Date -> Months_Passed)
    df['Date'] = pd.to_datetime(df['Adrtisement Date'], format='%d.%m.%Y', errors='coerce')
    min_date = pd.Timestamp('2019-01-01')
    df['Months_Passed'] = ((df['Date'].dt.year - min_date.year) * 12 + (df['Date'].dt.month - min_date.month)).fillna(0).astype(int)

    # F. EVET/HAYIR SÜTUNLARI
    binary_map = {'Yes': 1, 'No': 0, 'Available': 1, 'Absent': 0, 'Unknown': 0}
    for col in ['Elevator', 'Balcony', 'Furnished', 'Closed Garage', 'Security']:
        if col in df.columns:
            df[col + '_Binary'] = df[col].map(binary_map).fillna(0)
    
    # G. ISITMA -> KLİMA
    df['Air_Conditioning'] = df['Heating'].astype(str).apply(lambda x: 1 if 'climate' in x.lower() or 'klima' in x.lower() else 0)

    return df

df = transform_raw_data(df)

# ==========================================
# 3. TEMİZLİK VE FEATURE ENGINEERING
# ==========================================

# Eksik Veri Doldurma
impute_cols = ['m² (Net)', 'Building_Age_Num', 'Room_Count', 'Floor_Location_Clean']
for col in impute_cols:
    df[col] = df[col].fillna(df.groupby('Neighborhood')[col].transform('median'))
    df[col] = df[col].fillna(df[col].median())

# Net/Brüt Düzeltme
mask_swap = df['m² (Net)'] > df['m² (Gross)']
df.loc[mask_swap, ['m² (Net)', 'm² (Gross)']] = df.loc[mask_swap, ['m² (Gross)', 'm² (Net)']].values
df.loc[df['m² (Gross)'] < 10, 'm² (Gross)'] = df['m² (Net)'] 

# Temel Temizlik
df = df.dropna(subset=['Price_Cleaned', 'm² (Gross)'])
df = df[df['m² (Gross)'] > 10]

# Hedef Değişken: Birim Fiyat
df['Unit_Price_Real'] = df['Price_Cleaned'] / df['m² (Gross)']

# Outlier Temizliği (Hafifletilmiş)
df = df[df['Unit_Price_Real'].between(1000, 250000)]
df['Z_Score'] = df.groupby('District')['Unit_Price_Real'].transform(lambda x: (x - x.mean()) / x.std())
df = df[(df['Z_Score'].abs() < 3) | (df['Z_Score'].isna())]

# Özellik Mühendisliği (V16 Standartları)
df['Luxury_Score'] = (
    df.get('Throat', 0)*10 + df.get('Sea', 0)*6 + df.get('Closed Garage_Binary', 0)*4 +
    df.get('Security_Binary', 0)*3 + df.get('Smart House', 0)*3 + df['Air_Conditioning']*2 +
    df.get('Elevator_Binary', 0)*1
)
df['View_Score'] = df.get('Throat', 0)*4 + df.get('Sea', 0)*3 + df.get('Nature', 0)*1
df['Avg_Room_Area'] = df['m² (Net)'] / (df['Room_Count'] + 1)
df['Luxury_Per_M2'] = df['Luxury_Score'] / df['m² (Gross)']

# Kategorik Boşluk Doldurma
for col in ['District', 'Neighborhood', 'Heating']:
    df[col] = df[col].fillna('Unknown').astype(str)

# ==========================================
# 4. LOCAL SEGMENTATION & KNN
# ==========================================
print("🧠 Yerel Segmentasyon ve KNN Hesaplanıyor...")

# Local Segment (Senin Fikrin)
def get_local_segment(x):
    if len(x) < 10: return np.full(len(x), 1)
    return pd.qcut(x, 3, labels=[0, 1, 2])

df['Local_Segment'] = df.groupby('District')['Unit_Price_Real'].transform(get_local_segment).astype(int)
df['Stratify_Key'] = df['District'] + "_" + df['Local_Segment'].astype(str)

# Stratify Key Temizliği (Az geçenleri 'Other' yap)
counts = df['Stratify_Key'].value_counts()
df.loc[~df['Stratify_Key'].isin(counts[counts >= 5].index), 'Stratify_Key'] = 'Other'

# KNN (Robust)
knn_features = ['m² (Gross)', 'Room_Count', 'Building_Age_Num', 'Luxury_Score', 'Months_Passed', 'View_Score']
scaler = RobustScaler()
X_knn = scaler.fit_transform(df[knn_features].fillna(0))
knn = KNeighborsRegressor(n_neighbors=12, n_jobs=-1, weights='distance')
knn.fit(X_knn, df['Unit_Price_Real'])
df['KNN_Unit_Price_Pred'] = knn.predict(X_knn)

# ==========================================
# 5. EĞİTİM (CATBOOST)
# ==========================================
y = np.log1p(df['Unit_Price_Real'])
features = [
    'District', 'Neighborhood', 'Heating',
    'Room_Count', 'Salon_Count', 'm² (Gross)', 'm² (Net)',
    'Months_Passed', 'Building_Age_Num', 'Floor_Location_Clean',
    'Luxury_Score', 'View_Score', 'Avg_Room_Area', 'Luxury_Per_M2',
    'KNN_Unit_Price_Pred', 'Local_Segment',
    'Balcony_Binary', 'Furnished_Binary', 'Elevator_Binary', 'Closed Garage_Binary', 'Security_Binary'
]
features = [c for c in features if c in df.columns]

X = df[features].copy()
cat_features_indices = [X.columns.get_loc(c) for c in ['District', 'Neighborhood', 'Heating'] if c in X.columns]

# V16 Parametreleri
cat_params = {
    'iterations': 8000,
    'learning_rate': 0.012,
    'depth': 6, 
    'l2_leaf_reg': 10,
    'rsm': 0.6,
    'subsample': 0.75,
    'loss_function': 'RMSE',
    'eval_metric': 'RMSE',
    'random_seed': 42,
    'verbose': 0,
    'early_stopping_rounds': 700 
}

skf = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)

print(f"\n🚀 Eğitim Başlıyor (Hedef: %96+ Accuracy)...")

train_r2_scores, test_r2_scores = [], []
test_rmse_scores = []

for fold, (train_idx, val_idx) in enumerate(skf.split(X, df['Stratify_Key'])):
    X_train, y_train = X.iloc[train_idx], y.iloc[train_idx]
    X_val, y_val = X.iloc[val_idx], y.iloc[val_idx]
    m2_val = df.iloc[val_idx]['m² (Gross)'].values
    
    model = CatBoostRegressor(**cat_params)
    model.fit(X_train, y_train, cat_features=cat_features_indices, eval_set=(X_val, y_val))
    
    # Skorlar
    pred_val_unit = np.expm1(model.predict(X_val))
    actual_val_total = np.expm1(y_val) * m2_val
    pred_val_total = pred_val_unit * m2_val
    
    test_r2 = r2_score(actual_val_total, pred_val_total)
    test_rmse = np.sqrt(mean_squared_error(actual_val_total, pred_val_total))
    
    test_r2_scores.append(test_r2)
    test_rmse_scores.append(test_rmse)
    
    print(f"   📂 Fold {fold+1}: R² = %{test_r2*100:.2f} | RMSE = {test_rmse:,.0f} TL")

# ==========================================
# 6. KAYIT
# ==========================================
print("\n" + "="*60)
print(f"🏆 FİNAL ORTALAMA SKOR: %{np.mean(test_r2_scores) * 100:.2f}")
print("="*60)

print("💾 Final Model Tüm Veriyle Eğitiliyor...")
final_model = CatBoostRegressor(**cat_params)
final_model.fit(X, y, cat_features=cat_features_indices)
final_model.save_model("final_hackathon_model_v16_origin.cbm")
print("✅ Model 'final_hackathon_model_v16_origin.cbm' olarak kaydedildi.")