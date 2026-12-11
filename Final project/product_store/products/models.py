# products/models.py
from django.db import models


class Category(models.Model):
    category_id = models.IntegerField(primary_key=True)
    name = models.CharField(max_length=60, unique=True)

    class Meta:
        managed = False
        db_table = "categories"

    def __str__(self):
        return self.name


class Brand(models.Model):
    brand_id = models.IntegerField(primary_key=True)
    name = models.CharField(max_length=60, unique=True)

    class Meta:
        managed = False
        db_table = "brands"

    def __str__(self):
        return self.name


class Product(models.Model):
    product_id = models.IntegerField(primary_key=True)
    name = models.CharField(max_length=120, unique=True)
    category = models.ForeignKey(
        Category,
        on_delete=models.DO_NOTHING,
        db_column="category_id",
    )
    brand = models.ForeignKey(
        Brand,
        on_delete=models.DO_NOTHING,
        db_column="brand_id",
    )
    price = models.DecimalField(max_digits=10, decimal_places=2)
    stock_qty = models.IntegerField(default=0)
    reorder_level = models.IntegerField(default=10)

    class Meta:
        managed = False
        db_table = "products"

    def __str__(self):
        return self.name