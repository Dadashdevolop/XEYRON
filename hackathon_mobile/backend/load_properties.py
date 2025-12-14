import os
import django
from pathlib import Path

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'server.settings')
django.setup()

import pandas as pd
from api.models import Property

CSV_PATH = Path(__file__).resolve().parents[2] / 'hackathon_train_set.csv'

def load_properties():
    if not CSV_PATH.exists():
        raise FileNotFoundError(f"CSV not found: {CSV_PATH}")
    
    df = pd.read_csv(CSV_PATH, sep=';')
    
    # Temizle
    df['Price'] = df['Price'].astype(str).str.replace('.', '').str.replace(' TL', '').str.strip()
    df['Price'] = pd.to_numeric(df['Price'], errors='coerce')
    
    # Batch yükle
    properties = []
    for _, row in df.iterrows():
        price_val = pd.to_numeric(row.get('Price'), errors='coerce')
        gross_val = pd.to_numeric(row.get('m² (Gross)'), errors='coerce')
        net_val = pd.to_numeric(row.get('m² (Net)'), errors='coerce')
        floors_val = pd.to_numeric(row.get('Number of floors'), errors='coerce')
        baths_val = pd.to_numeric(row.get('Number of bathrooms'), errors='coerce')

        prop = Property(
            district=str(row.get('District', '')).strip(),
            neighborhood=str(row.get('Neighborhood', '')).strip(),
            price_text=str(row.get('Price', '')).strip(),
            price=int(price_val) if pd.notna(price_val) else None,
            advertisement_date=str(row.get('Adrtisement Date', '')).strip(),
            gross_area=float(gross_val) if pd.notna(gross_val) else None,
            net_area=float(net_val) if pd.notna(net_val) else None,
            rooms=str(row.get('Number of rooms', '')).strip(),
            building_age=str(row.get('Building Age', '')).strip(),
            floor_location=str(row.get('Floor location', '')).strip(),
            num_floors=int(floors_val) if pd.notna(floors_val) else None,
            heating=str(row.get('Heating', '')).strip(),
            bathrooms=int(baths_val) if pd.notna(baths_val) else None,
            furnished=str(row.get('Furnished', '')).strip(),
        )
        properties.append(prop)
    
    # Temizle
    Property.objects.all().delete()
    
    # Toplu yükle
    Property.objects.bulk_create(properties, batch_size=1000)
    print(f"✅ {len(properties)} property yüklendi!")

if __name__ == '__main__':
    load_properties()
