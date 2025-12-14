import pandas as pd
import numpy as np
from catboost import CatBoostRegressor
from sklearn.model_selection import KFold
from sklearn.metrics import mean_absolute_percentage_error, r2_score, mean_squared_error
from sklearn.neighbors import KNeighborsRegressor
from sklearn.preprocessing import StandardScaler
import warnings
import time

warnings.filterwarnings('ignore')

print("\n" + "="*70)
print("🚀 V14.0 'SLOW & STEADY' | HEDEF: MİNİMUM OVERFITTING & DÜŞÜK RMSE")
print("="*70)

start_time = time.time()

# ==========================================
# 1. VERİ YÜKLEME VE HASSAS TEMİZLİK
# ==========================================
df = pd.read_csv('final_hackathon_data.csv', sep=';')

def clean_price_safe(val):
    if pd.isna(val): return np.nan
    try: return float(val)
    except: return float(str(val).replace('.', '').replace(' TL', '').strip())

df['Price_Cleaned'] = df['Price'].apply(clean_price_safe)

# Sayısal Dönüşümler
numeric_cols = ['m² (Gross)', 'm² (Net)', 'Room_Count', 'Salon_Count', 'Building_Age_Num', 'Floor_Location_Clean']
for col in numeric_cols:
    df[col] = pd.to_numeric(df[col], errors='coerce')

for col in ['District', 'Neighborhood', 'Heating']:
    df[col] = df[col].fillna('Unknown').astype(str)

# --- AKILLI DOLDURMA ---
impute_cols = ['m² (Net)', 'Building_Age_Num', 'Room_Count', 'Floor_Location_Clean']
for col in impute_cols:
    df[col] = df[col].fillna(df.groupby('Neighborhood')[col].transform('median'))
    df[col] = df[col].fillna(df[col].median())

# --- TEMİZLİK (Birim Fiyat Odaklı) ---
df = df.dropna(subset=['Price_Cleaned', 'm² (Gross)'])
df = df[df['m² (Gross)'] > 10]

# Birim Fiyat Hesabı
df['Unit_Price_Real'] = df['Price_Cleaned'] / df['m² (Gross)']

# İstanbul Gerçekleri: Çok sıkı filtre yerine, Z-Score ile "istatistiksel çöpü" atıyoruz.
# Fiyat filtresini biraz gevşettik ki gerçek lüks evleri "hata" sanıp atmasın.
df = df[df['Unit_Price_Real'].between(1000, 200000)] 

# Z-Score Temizliği (İlçe Bazlı - 3 Sigma)
df['Z_Score'] = df.groupby('District')['Unit_Price_Real'].transform(lambda x: (x - x.mean()) / x.std())
df = df[(df['Z_Score'].abs() < 3) | (df['Z_Score'].isna())]

# Net m² Mantık Hatası
mask_swap = df['m² (Net)'] > df['m² (Gross)']
df.loc[mask_swap, ['m² (Net)', 'm² (Gross)']] = df.loc[mask_swap, ['m² (Gross)', 'm² (Net)']].values

# ==========================================
# 2. FEATURE ENGINEERING (KNN DESTEKLİ)
# ==========================================

# A. Tarih
df['Date'] = pd.to_datetime(df['Adrtisement Date'], format='%d.%m.%Y', errors='coerce')
min_date = df['Date'].min()
df['Months_Passed'] = ((df['Date'].dt.year - min_date.year) * 12 + (df['Date'].dt.month - min_date.month)).fillna(0).astype(int)

# B. Lüks ve Manzara Skorları
df['Air_Conditioning'] = df['Heating'].astype(str).apply(lambda x: 1 if 'climate' in x.lower() or 'klima' in x.lower() else 0)

df['Luxury_Score'] = (
    df.get('Throat', 0)*8 +       
    df.get('Sea', 0)*5 +           
    df.get('Closed Garage', 0)*4 + 
    df.get('Security', 0)*3 +
    df.get('Smart House', 0)*2 +
    df['Air_Conditioning']*2 +
    df.get('Elevator_Binary', 0)*1
)

df['View_Score'] = df.get('Throat', 0)*3 + df.get('Sea', 0)*2 + df.get('Nature', 0)*1

# C. Ferahlık
df['Avg_Room_Area'] = df['m² (Net)'] / (df['Room_Count'] + 1)

# D. KNN FEATURE (Dikkatli Kullanım)
# Overfitting'i azaltmak için KNN komşu sayısını 5'ten 10'a çıkarıyoruz.
# Böylece model tek bir eve değil, genel çevreye odaklanır.
print("🧠 KNN Özellikleri Hesaplanıyor (10 Komşu)...")
knn_features = ['m² (Gross)', 'Room_Count', 'Building_Age_Num', 'Luxury_Score', 'Months_Passed']
scaler = StandardScaler()
X_knn = scaler.fit_transform(df[knn_features].fillna(0))

knn = KNeighborsRegressor(n_neighbors=10, n_jobs=-1) # Komşu sayısı arttı = Genelleme arttı
knn.fit(X_knn, df['Unit_Price_Real'])
df['KNN_Unit_Price_Pred'] = knn.predict(X_knn) 

# Eksik olabilecek binary kolonları güvenli doldur (model isimleri backend ile hizalı)
for col in ['Balcony', 'Furnished', 'Closed Garage', 'Security', 'Elevator_Binary']:
    if col not in df.columns:
        df[col] = 0
    df[col] = df[col].fillna(0)

# Backend model adlarıyla eşleşmesi için "Elevator" kolonunu üret
if 'Elevator' not in df.columns:
    df['Elevator'] = df.get('Elevator_Binary', 0)
else:
    df['Elevator'] = df['Elevator'].fillna(df.get('Elevator_Binary', 0)).fillna(0)

# ==========================================
# 3. YAVAŞLATILMIŞ EĞİTİM (REGULARIZED)
# ==========================================

y = np.log1p(df['Unit_Price_Real'])

features = [
    'District', 'Neighborhood', 'Heating',
    'Room_Count', 'Salon_Count', 'm² (Gross)', 'm² (Net)',
    'Months_Passed', 'Building_Age_Num', 'Floor_Location_Clean',
    'Luxury_Score', 'View_Score', 'Avg_Room_Area',
    'KNN_Unit_Price_Pred',
    'Balcony', 'Furnished', 'Elevator', 'Closed Garage', 'Security'
]
features = [c for c in features if c in df.columns]

X = df[features].copy()

# CatBoost Parametreleri (KAPLUMBAĞA MODU 🐢)
cat_params = {
    'iterations': 1200,          # Daha kısa eğitim süresi
    'learning_rate': 0.03,
    'depth': 6,
    'l2_leaf_reg': 9,
    'subsample': 0.7,
    'loss_function': 'RMSE',
    'eval_metric': 'RMSE',
    'random_seed': 42,
    'verbose': 100,              # Eğitimi izlemek için
    'allow_writing_files': False,
    'early_stopping_rounds': 100,
    'thread_count': 6,
}

cat_features_indices = [X.columns.get_loc(c) for c in ['District', 'Neighborhood', 'Heating'] if c in X.columns]

# 3-Fold CV (daha hızlı)
kf = KFold(n_splits=3, shuffle=True, random_state=42)
train_r2_scores, test_r2_scores = [], []
test_mape_scores, test_rmse_scores = [], []

print(f"\n🚀 Eğitim Başlıyor (Slow & Steady)...")

for fold, (train_idx, val_idx) in enumerate(kf.split(X, y)):
    X_train, y_train = X.iloc[train_idx], y.iloc[train_idx]
    X_val, y_val = X.iloc[val_idx], y.iloc[val_idx]
    
    m2_train = df.iloc[train_idx]['m² (Gross)'].values
    m2_val = df.iloc[val_idx]['m² (Gross)'].values

    model = CatBoostRegressor(**cat_params)
    model.fit(X_train, y_train, cat_features=cat_features_indices, eval_set=(X_val, y_val))
    
    # Skorlar (Geri Dönüşüm)
    pred_train_unit = np.expm1(model.predict(X_train))
    actual_train_total = np.expm1(y_train) * m2_train
    pred_train_total = pred_train_unit * m2_train
    train_r2 = r2_score(actual_train_total, pred_train_total)

    pred_val_unit = np.expm1(model.predict(X_val))
    actual_val_total = np.expm1(y_val) * m2_val
    pred_val_total = pred_val_unit * m2_val
    
    test_r2 = r2_score(actual_val_total, pred_val_total)
    test_mape = mean_absolute_percentage_error(actual_val_total, pred_val_total)
    test_rmse = np.sqrt(mean_squared_error(actual_val_total, pred_val_total))

    train_r2_scores.append(train_r2)
    test_r2_scores.append(test_r2)
    test_mape_scores.append(test_mape)
    test_rmse_scores.append(test_rmse)
    
    diff = train_r2 - test_r2
    status = "✅ TEMİZ" if diff < 0.05 else ("⚠️ RİSKLİ" if diff < 0.10 else "🚨 OVERFITTING!")
    
    print(f"   📂 Fold {fold+1}: Train R²=%{train_r2*100:.1f} | Test R²=%{test_r2*100:.1f} (Fark: {diff:.3f}) -> {status}")
    print(f"              RMSE = {test_rmse:,.0f} TL | MAPE = %{test_mape*100:.2f}")

# ==========================================
# 4. SONUÇ
# ==========================================
print("\n" + "="*60)
print("🏆 V14.0 SONUÇLARI")
print("="*60)
print(f"⏱️ Süre: {time.time() - start_time:.1f} saniye")
print(f"✅ ORT. TRAIN R²:   %{np.mean(train_r2_scores) * 100:.2f}")
print(f"✅ ORT. TEST R²:    %{np.mean(test_r2_scores) * 100:.2f}")
print(f"✅ ORT. MAPE:       %{np.mean(test_mape_scores) * 100:.2f}")
print(f"✅ ORT. RMSE:       {np.mean(test_rmse_scores):,.0f} TL")
print("-" * 60)

# ==========================================
# 5. TÜM VERİYLE FİNAL MODEL VE KAYIT
# ==========================================
print("\n💾 Tüm veri ile final model eğitiliyor ve kaydediliyor...")
final_model = CatBoostRegressor(**cat_params)
final_model.fit(X, y, cat_features=cat_features_indices)
model_path = 'final_hackathon_model_v16_local.cbm'
final_model.save_model(model_path)
print(f"✅ Model kaydedildi: {model_path}")