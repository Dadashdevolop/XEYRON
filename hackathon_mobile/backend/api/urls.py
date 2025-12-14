from django.urls import path
from .views import (
	predict_rent,
	get_properties,
	get_locations,
	favorites_view,
	register_user,
	login_user,
	profile_info,
)

urlpatterns = [
    path('predict', predict_rent, name='predict_rent'),
    path('properties', get_properties, name='get_properties'),
    path('locations', get_locations, name='get_locations'),
    path('favorites', favorites_view, name='favorites_view'),
    path('auth/register', register_user, name='register_user'),
    path('auth/login', login_user, name='login_user'),
    path('auth/profile', profile_info, name='profile_info'),
]
