from django.db import models

# Create your models here.


class Property(models.Model):
    district = models.CharField(max_length=100, blank=True)
    neighborhood = models.CharField(max_length=100, blank=True)
    price = models.BigIntegerField(null=True, blank=True)
    price_text = models.CharField(max_length=50, blank=True)
    advertisement_date = models.CharField(max_length=20, blank=True)
    gross_area = models.FloatField(null=True, blank=True)
    net_area = models.FloatField(null=True, blank=True)
    rooms = models.CharField(max_length=20, blank=True)
    building_age = models.CharField(max_length=50, blank=True)
    floor_location = models.CharField(max_length=50, blank=True)
    num_floors = models.IntegerField(null=True, blank=True)
    heating = models.CharField(max_length=100, blank=True)
    bathrooms = models.IntegerField(null=True, blank=True)
    furnished = models.CharField(max_length=20, blank=True)
    available_loan = models.BooleanField(default=True)
    balcony = models.BooleanField(default=False)
    image_url = models.URLField(max_length=300, blank=True)

    class Meta:
        ordering = ['-price']

    def __str__(self):
        return f"{self.district} - {self.neighborhood} ({self.price} TL)"


class Favorite(models.Model):
    user_id = models.CharField(max_length=100)
    property = models.ForeignKey(Property, on_delete=models.CASCADE, related_name='favorites')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('user_id', 'property')
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.user_id} -> {self.property_id}"
