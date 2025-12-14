from rest_framework.decorators import api_view
from rest_framework.response import Response
from rest_framework import status
import os
from pathlib import Path
from datetime import datetime
import numpy as np
from .models import Property, Favorite
import json
from django.core.paginator import Paginator
from django.contrib.auth import authenticate
from django.contrib.auth.models import User

try:
	from catboost import CatBoostRegressor, Pool  # type: ignore
	_catboost_available = True
except Exception:
	_catboost_available = False
	CatBoostRegressor = None  # type: ignore
	Pool = None  # type: ignore

try:
	import joblib  # type: ignore
	_joblib_available = True
except Exception:
	_joblib_available = False

BASE_DIR = Path(__file__).resolve().parent.parent  # backend/
ENSEMBLE_MODEL_PATHS = [
	Path(r"D:/emlak yapay zeka/hackathon_mobile/backend/final_hackathon_model_v16_local.cbm"),
	Path(r"D:/emlak yapay zeka/hackathon_mobile/backend/final_hackathon_model_v16_local2.cbm"),
	Path(r"D:/emlak yapay zeka/hackathon_mobile/backend/final_hackathon_model_v16_origin.cbm"),
]

MODEL_PATHS = [
	Path(r"D:/emlak yapay zeka/train2_final_model.cbm"),
	BASE_DIR / 'train2_final_model.cbm',
]
SK_MODEL_PATH = BASE_DIR / 'model.pkl'

# Feature order must exactly match train2_final_model.cbm
FEATURE_ORDER = [
	'm² (Gross)',
	'm² (Net)',
	'Neighborhood',
	'District',
	'Building Age',
	'Number of bathrooms',
	'Floor location',
	'Number of floors',
	'Heating',
	'Number of rooms',
	'Adrtisement Date',
	'Air conditioning',
	'Throat',
	'Site',
	'Parking Lot',
	'Security',
	'Elevator',
	'Sea',
	'Bosphorus Bridges',
	'Metro',
	'Marmaray',
	'm2_per_room',
	'area_loss',
]
CAT_FEATURE_INDICES = [2, 3, 6, 8]  # Neighborhood, District, Floor location, Heating
_model_features = FEATURE_ORDER
_cat_indices = CAT_FEATURE_INDICES
_cb_models = []  # list of tuples (model, feature_names, cat_indices, path)

_model = None  # Can be CatBoost model or (sk_estimator, feature_cols)

def _get_model():
	global _model
	global _model_features
	global _cat_indices
	if _model is None:
		# Prefer CatBoost if available and file exists
		candidate = next((p for p in MODEL_PATHS if p.exists()), None)
		if _catboost_available and candidate is not None:
			m = CatBoostRegressor()
			m.load_model(candidate)
			_model = m
			try:
				_model_features = list(m.feature_names_)
			except Exception:
				_model_features = FEATURE_ORDER
			try:
				_cat_indices = list(m.get_cat_feature_indices())
			except Exception:
				_cat_indices = CAT_FEATURE_INDICES
		elif _joblib_available and SK_MODEL_PATH.exists():
			loaded = joblib.load(SK_MODEL_PATH)
			if isinstance(loaded, tuple) and len(loaded) == 2:
				_model = ('sk', loaded[0], loaded[1])  # estimator, feature_cols
			else:
				_model = ('sk', loaded, None)
		else:
			return None
	return _model


def _ensure_cb_models():
	"""Load ensemble CatBoost models if available."""
	global _cb_models
	if _cb_models:
		return _cb_models
	if not _catboost_available:
		return []
	for path in ENSEMBLE_MODEL_PATHS:
		if not path.exists():
			continue
		try:
			m = CatBoostRegressor()
			m.load_model(path)
			feat = list(m.feature_names_) if getattr(m, 'feature_names_', None) else FEATURE_ORDER
			cats = list(m.get_cat_feature_indices()) if hasattr(m, 'get_cat_feature_indices') else CAT_FEATURE_INDICES
			_cb_models.append((m, feat, cats, path))
		except Exception:
			continue
	return _cb_models

def _json_body(request):
	try:
		return json.loads(request.body)
	except Exception:
		return {}

def _safe_float(val, default=0.0):
	try:
		if val is None:
			return float(default)
		return float(val)
	except (TypeError, ValueError):
		return float(default)


def _parse_rooms(data):
	rooms_text = str(data.get('rooms') or data.get('rooms_text') or '').strip()
	rooms_num = data.get('rooms_num')
	if rooms_text:
		if '+' in rooms_text:
			parts = rooms_text.split('+')
			try:
				room_count = float(parts[0])
			except ValueError:
				room_count = _safe_float(rooms_num, 0)
			salon_count = _safe_float(parts[1] if len(parts) > 1 else 0, 0)
		else:
			room_count = _safe_float(rooms_text, _safe_float(rooms_num, 0))
			salon_count = 0.0
	else:
		room_count = _safe_float(rooms_num, 0)
		salon_count = 0.0
	return room_count, salon_count


def _clean_floor(val):
	text = str(val or '').lower()
	if any(k in text for k in ['garden', 'bahçe', 'entrance', 'giriş', 'ground', 'zemin', 'yüksek']):
		return 0
	if 'kot 1' in text or 'bodrum' in text:
		return -1
	if 'kot 2' in text:
		return -2
	if 'kot 3' in text:
		return -3
	try:
		return float(text)
	except ValueError:
		return 0.0


def _bool_flag(val):
	if isinstance(val, bool):
		return 1 if val else 0
	text = str(val or '').lower()
	return 1 if text in {'1', 'true', 'yes', 'evet', 'var', 'available'} else 0


def _months_from_date(date_str):
	if not date_str:
		return 60  # reasonable default (~5 years after 2019-01-01)
	for fmt in ('%d.%m.%Y', '%Y-%m-%d', '%d/%m/%Y'):
		try:
			dt = datetime.strptime(date_str, fmt)
			min_date = datetime(2019, 1, 1)
			return max(0, (dt.year - min_date.year) * 12 + (dt.month - min_date.month))
		except ValueError:
			continue
	return 60


def _build_feature_row(data):
	"""Create a unified feature row covering all model schemas (v16 + train2)."""
	# Parse numeric basics
	net_m2 = _safe_float(data.get('net_m2') or data.get('net_area'))
	gross_m2 = _safe_float(data.get('gross_m2') or data.get('gross_area'), net_m2)
	building_age_years = _safe_float(data.get('building_age_years') or data.get('building_age'))
	floor_location_raw = str(data.get('floor_location', '')).strip()
	num_floors = _safe_float(data.get('num_floors') or data.get('building_floors'), 0)

	room_count, salon_count = _parse_rooms(data)
	salon_count = _safe_float(data.get('salon_count'), salon_count)
	number_of_rooms = room_count + salon_count
	floor_clean = _clean_floor(floor_location_raw)
	months_passed = _months_from_date(data.get('advertisement_date'))
	adv_date_ts = None
	for fmt in ('%d.%m.%Y', '%Y-%m-%d', '%d/%m/%Y'):
		try:
			adv_date_ts = datetime.strptime(str(data.get('advertisement_date') or ''), fmt).timestamp()
			break
		except Exception:
			continue
	adv_date_ts = adv_date_ts or 0

	district = str(data.get('district') or 'Unknown')
	neighborhood = str(data.get('neighborhood') or 'Unknown')
	heating = str(data.get('heating') or 'Unknown')
	bathrooms = _safe_float(data.get('bathrooms'), 1)

	balcony = _bool_flag(data.get('balcony'))
	furnished = _bool_flag(data.get('furnished'))
	elevator = _bool_flag(data.get('elevator'))
	closed_garage = _bool_flag(data.get('closed_garage') or data.get('parking'))
	security = _bool_flag(data.get('security'))
	air_conditioning = 1 if 'klima' in heating.lower() or 'climate' in heating.lower() else 0

	# Optional location/amenity flags default 0
	throat = _bool_flag(data.get('throat'))
	site = _bool_flag(data.get('site'))
	parking_lot = closed_garage
	sea = _bool_flag(data.get('sea'))
	bosphorus = _bool_flag(data.get('bosphorus_bridges'))
	metro = _bool_flag(data.get('metro'))
	marmaray = _bool_flag(data.get('marmaray'))

	m2_per_room = net_m2 / number_of_rooms if number_of_rooms > 0 else 0.0
	area_loss = gross_m2 - net_m2
	luxury_score = (
		throat * 10 + sea * 6 + closed_garage * 4 + security * 3 + air_conditioning * 2 + elevator * 1
	)
	view_score = throat * 3 + sea * 2
	luxury_per_m2 = luxury_score / gross_m2 if gross_m2 else 0
	knn_unit_price_pred = _safe_float(data.get('knn_unit_price_pred'))
	local_segment = int(_safe_float(data.get('local_segment'), 1))

	feature_row = {
		# Train2 schema
		'm² (Gross)': gross_m2,
		'm² (Net)': net_m2,
		'Neighborhood': neighborhood,
		'District': district,
		'Building Age': building_age_years,
		'Number of bathrooms': bathrooms,
		'Floor location': floor_location_raw,
		'Number of floors': num_floors,
		'Heating': heating,
		'Number of rooms': number_of_rooms,
		'Adrtisement Date': adv_date_ts,
		'Air conditioning': air_conditioning,
		'Throat': throat,
		'Site': site,
		'Parking Lot': parking_lot,
		'Security': security,
		'Elevator': elevator,
		'Sea': sea,
		'Bosphorus Bridges': bosphorus,
		'Metro': metro,
		'Marmaray': marmaray,
		'm2_per_room': m2_per_room,
		'area_loss': area_loss,
		'District_Tier': 3,

		# V16 schema
		'Room_Count': room_count,
		'Salon_Count': salon_count,
		'Months_Passed': months_passed,
		'Building_Age_Num': building_age_years,
		'Floor_Location_Clean': floor_clean,
		'Luxury_Score': luxury_score,
		'View_Score': view_score,
		'Avg_Room_Area': net_m2 / (room_count + 1) if (room_count + 1) else 0,
		'KNN_Unit_Price_Pred': knn_unit_price_pred,
		'Balcony': balcony,
		'Furnished': furnished,
		'Elevator_Binary': elevator,
		'Closed Garage': closed_garage,
		'Closed Garage_Binary': closed_garage,
		'Security_Binary': security,
		'Balcony_Binary': balcony,
		'Furnished_Binary': furnished,
		'Local_Segment': local_segment,
		'Luxury_Per_M2': luxury_per_m2,
		'Air_Conditioning': air_conditioning,
	}
	context = {
		'room_count': room_count,
		'building_age_years': building_age_years,
		'floor_location_raw': floor_location_raw,
		'net_m2': net_m2,
	}
	return feature_row, gross_m2, context

@api_view(['POST'])
def predict_rent(request):
	models = _ensure_cb_models()
	model = _get_model()  # fallback loader (single CatBoost or sklearn)
	if not models and model is None:
		paths = ENSEMBLE_MODEL_PATHS + MODEL_PATHS + [SK_MODEL_PATH]
		return Response({'error': 'Model not found. Checked paths: ' + ', '.join(str(p) for p in paths)}, status=status.HTTP_503_SERVICE_UNAVAILABLE)

	feature_row, gross_m2, ctx = _build_feature_row(request.data)

	# CatBoost ensemble path
	if models:
		unit_preds = []
		for m, feat_names, cat_idx, path in models:
			row = [feature_row.get(col, 0) for col in feat_names]
			pool = Pool(data=[row], feature_names=feat_names, cat_features=cat_idx)
			try:
				pred_log_unit = float(m.predict(pool)[0])
			except Exception as exc:
				return Response({'error': f'Prediction failed for {path.name}: {exc}'}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
			unit_preds.append(np.expm1(pred_log_unit))
		pred_unit_price = float(np.mean(unit_preds))
		pred_total = pred_unit_price * gross_m2
		return Response({'predicted_price': float(pred_total), 'unit_price': pred_unit_price})

	# Single CatBoost fallback
	if _catboost_available and not isinstance(model, tuple):
		feature_names = _model_features or FEATURE_ORDER
		cat_indices = _cat_indices or CAT_FEATURE_INDICES
		row = [feature_row.get(col, 0) for col in feature_names]
		pool = Pool(
			data=[row],
			feature_names=feature_names,
			cat_features=cat_indices,
		)
		pred_log_unit = float(model.predict(pool)[0])
		pred_unit_price = np.expm1(pred_log_unit)
		pred_total = pred_unit_price * gross_m2
		return Response({'predicted_price': float(pred_total), 'unit_price': float(pred_unit_price)})

	# sklearn fallback (kept simple to avoid breaking existing models)
	if isinstance(model, tuple) and len(model) == 3 and model[0] == 'sk':
		estimator, feature_cols = model[1], model[2]
		base = {
			'rooms_num': ctx.get('room_count', 0),
			'net_m2': ctx.get('net_m2', 0),
			'building_age_years': ctx.get('building_age_years', 0),
		}
		if feature_cols:
			features = base.copy()
			for col in feature_cols:
				if col.startswith('floor_location_'):
					features[col] = 1.0 if col == f"floor_location_{ctx.get('floor_location_raw', '')}" else 0.0
				elif col == 'floor_location_nan':
					features[col] = 1.0 if ctx.get('floor_location_raw', '') == '' else 0.0
				elif col not in features:
					features[col] = 0.0
			X = np.array([[features[c] for c in feature_cols]], dtype=float)
		else:
			X = np.array([[room_count, net_m2, building_age_years]], dtype=float)
		y_pred = float(estimator.predict(X)[0])
		return Response({'predicted_price': y_pred})

	return Response({'error': 'No valid model loaded'}, status=status.HTTP_503_SERVICE_UNAVAILABLE)



@api_view(['GET', 'POST'])
def get_properties(request):
	if request.method == 'POST':
		data = request.data
		try:
			price = data.get('price')
			price_val = int(float(str(price).replace(',', '').replace('.', ''))) if price is not None else None
		except ValueError:
			return Response({'error': 'Invalid price'}, status=status.HTTP_400_BAD_REQUEST)

		prop = Property.objects.create(
			district=data.get('district', '')[:100],
			neighborhood=data.get('neighborhood', '')[:100],
			price=price_val,
			price_text=str(data.get('price_text') or price),
			advertisement_date=str(data.get('advertisement_date', '')),
			gross_area=_safe_float_nullable(data.get('gross_area')),
			net_area=_safe_float_nullable(data.get('net_area')),
			rooms=str(data.get('rooms', '')),
			building_age=str(data.get('building_age', '')),
			floor_location=str(data.get('floor_location', '')),
			num_floors=_safe_int(data.get('num_floors')),
			heating=str(data.get('heating', '')),
			bathrooms=_safe_int(data.get('bathrooms')),
			furnished=str(data.get('furnished', '')),
			available_loan=bool(data.get('available_loan', True)),
			balcony=bool(data.get('balcony', False)),
			image_url=str(data.get('image_url', ''))[:300],
		)

		return Response(_property_to_dict(prop), status=status.HTTP_201_CREATED)

	# GET branch
	page = request.GET.get('page', 1)
	limit = int(request.GET.get('limit', 30))
	limit = max(1, min(limit, 30))  # cap page size to 30

	qs = Property.objects.all()

	district = request.GET.get('district')
	if district:
		qs = qs.filter(district__icontains=district)

	neighborhood = request.GET.get('neighborhood')
	if neighborhood:
		qs = qs.filter(neighborhood__icontains=neighborhood)

	rooms = request.GET.get('rooms')
	if rooms:
		qs = qs.filter(rooms__icontains=rooms)

	floor_loc = request.GET.get('floor')
	if floor_loc:
		qs = qs.filter(floor_location__icontains=floor_loc)

	heating = request.GET.get('heating')
	if heating:
		qs = qs.filter(heating__icontains=heating)

	net_min = request.GET.get('net_min')
	if net_min:
		qs = qs.filter(net_area__gte=net_min)

	net_max = request.GET.get('net_max')
	if net_max:
		qs = qs.filter(net_area__lte=net_max)

	paginator = Paginator(qs, limit)
	page_obj = paginator.get_page(page)

	data = [_property_to_dict(p) for p in page_obj]

	return Response({
		'count': paginator.count,
		'total_pages': paginator.num_pages,
		'page_size': limit,
		'current_page': page_obj.number,
		'next': page_obj.next_page_number() if page_obj.has_next() else None,
		'previous': page_obj.previous_page_number() if page_obj.has_previous() else None,
		'results': data,
	})


@api_view(['GET'])
def get_locations(request):
	district = request.GET.get('district')
	if district:
		neighborhoods_qs = (
			Property.objects.filter(district__iexact=district)
			.values_list('neighborhood', flat=True)
		)
		uniq = {}
		for nb in neighborhoods_qs:
			if not nb:
				continue
			clean = nb.strip()
			if not clean:
				continue
			key = clean.lower()
			if key not in uniq:
				uniq[key] = clean
		return Response({'neighborhoods': sorted(uniq.values())})

	districts_qs = Property.objects.values_list('district', flat=True)
	building_age_qs = Property.objects.values_list('building_age', flat=True)
	rooms_qs = Property.objects.values_list('rooms', flat=True)
	floor_qs = Property.objects.values_list('floor_location', flat=True)
	heating_qs = Property.objects.values_list('heating', flat=True)
	net_qs = Property.objects.values_list('net_area', flat=True)
	gross_qs = Property.objects.values_list('gross_area', flat=True)

	districts = {d.strip() for d in districts_qs if d and d.strip()}
	building_ages = {b.strip() for b in building_age_qs if b and b.strip()}
	rooms = {r.strip() for r in rooms_qs if r and r.strip()}
	floors = {f.strip() for f in floor_qs if f and f.strip()}
	heating = {h.strip() for h in heating_qs if h and h.strip()}

	# Collect distinct numeric areas (trim to top 50 sorted)
	def _clean_numeric_list(qs):
		vals = []
		for v in qs:
			try:
				vals.append(float(v))
			except (TypeError, ValueError):
				continue
		return sorted(set(vals))[:50]

	net_areas = _clean_numeric_list(net_qs)
	gross_areas = _clean_numeric_list(gross_qs)

	return Response({
		'districts': sorted(districts),
		'building_ages': sorted(building_ages),
		'rooms': sorted(rooms),
		'floor_locations': sorted(floors),
		'heating': sorted(heating),
		'net_areas': net_areas,
		'gross_areas': gross_areas,
	})


@api_view(['GET', 'POST', 'DELETE'])
def favorites_view(request):
	user_id = request.GET.get('user_id') or request.data.get('user_id')
	if not user_id:
		return Response({'error': 'user_id is required'}, status=status.HTTP_400_BAD_REQUEST)

	if request.method == 'GET':
		favs = Favorite.objects.filter(user_id=user_id).select_related('property')
		return Response({
			'favorites': [
				{
					'id': f.property_id,
					'property': _property_to_dict(f.property),
				}
				for f in favs
			]
		})

	prop_id = request.data.get('property_id')
	if not prop_id:
		return Response({'error': 'property_id is required'}, status=status.HTTP_400_BAD_REQUEST)

	try:
		prop = Property.objects.get(id=prop_id)
	except Property.DoesNotExist:
		return Response({'error': 'Property not found'}, status=status.HTTP_404_NOT_FOUND)

	if request.method == 'POST':
		fav, created = Favorite.objects.get_or_create(user_id=user_id, property=prop)
		return Response({'status': 'added' if created else 'exists'})

	if request.method == 'DELETE':
		Favorite.objects.filter(user_id=user_id, property=prop).delete()
		return Response({'status': 'removed'})

	return Response(status=status.HTTP_405_METHOD_NOT_ALLOWED)


@api_view(['POST'])
def register_user(request):
	data = _json_body(request)
	username = str(data.get('username') or '').strip()
	email = str(data.get('email') or '').strip()
	password = data.get('password')

	if not username or not email or not password:
		return Response({'error': 'username, email, password are required'}, status=status.HTTP_400_BAD_REQUEST)

	if User.objects.filter(username__iexact=username).exists():
		return Response({'error': 'username_taken'}, status=status.HTTP_400_BAD_REQUEST)

	if User.objects.filter(email__iexact=email).exists():
		return Response({'error': 'email_taken'}, status=status.HTTP_400_BAD_REQUEST)

	user = User.objects.create_user(username=username, email=email, password=password)
	return Response({'id': user.id, 'username': user.username, 'email': user.email}, status=status.HTTP_201_CREATED)


@api_view(['POST'])
def login_user(request):
	data = _json_body(request)
	username = str(data.get('username') or '').strip()
	email = str(data.get('email') or '').strip()
	password = data.get('password')

	if not password or (not username and not email):
		return Response({'error': 'username_or_email_required'}, status=status.HTTP_400_BAD_REQUEST)

	lookup_username = username
	if not lookup_username and email:
		try:
			lookup_username = User.objects.get(email__iexact=email).username
		except User.DoesNotExist:
			return Response({'error': 'invalid_credentials'}, status=status.HTTP_400_BAD_REQUEST)

	user = authenticate(username=lookup_username, password=password)
	if user is None:
		return Response({'error': 'invalid_credentials'}, status=status.HTTP_400_BAD_REQUEST)

	return Response({'id': user.id, 'username': user.username, 'email': user.email})


@api_view(['GET'])
def profile_info(request):
	user_id = request.GET.get('user_id')
	if not user_id:
		return Response({'error': 'user_id is required'}, status=status.HTTP_400_BAD_REQUEST)

	try:
		user = User.objects.get(id=user_id)
	except User.DoesNotExist:
		return Response({'error': 'not_found'}, status=status.HTTP_404_NOT_FOUND)

	return Response({'id': user.id, 'username': user.username, 'email': user.email})
def _safe_float_nullable(val):
	try:
		return float(val)
	except (TypeError, ValueError):
		return None


def _safe_int(val):
	try:
		return int(val)
	except (TypeError, ValueError):
		return None


def _property_to_dict(p: Property):
	return {
		'id': p.id,
		'district': p.district,
		'neighborhood': p.neighborhood,
		'price': p.price,
		'price_text': p.price_text,
		'advertisement_date': p.advertisement_date,
		'gross_area': p.gross_area,
		'net_area': p.net_area,
		'rooms': p.rooms,
		'building_age': p.building_age,
		'floor_location': p.floor_location,
		'num_floors': p.num_floors,
		'heating': p.heating,
		'bathrooms': p.bathrooms,
		'furnished': p.furnished,
		'available_loan': p.available_loan,
		'balcony': p.balcony,
		'image_url': p.image_url,
	}
# Create your views here.
