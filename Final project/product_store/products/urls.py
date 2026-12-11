# products/urls.py
from django.urls import path
from . import views

urlpatterns = [
    path("", views.add_product, name="add_product"),
    path("all/", views.product_list, name="product_list"),
]