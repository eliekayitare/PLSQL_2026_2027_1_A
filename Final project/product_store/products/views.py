# products/views.py
from django.contrib import messages
from django.db import connection
from django.shortcuts import redirect, render
from .forms import ProductForm
from .models import Product


def add_product(request):
    if request.method == "POST":
        form = ProductForm(request.POST)
        if form.is_valid():
            cleaned = form.cleaned_data
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    INSERT INTO products (
                        name,
                        category_id,
                        brand_id,
                        price,
                        stock_qty,
                        reorder_level
                    )
                    VALUES (%s, %s, %s, %s, %s, %s)
                    """,
                    [
                        cleaned["name"],
                        cleaned["category"].pk,
                        cleaned["brand"].pk,
                        cleaned["price"],
                        cleaned["stock_qty"],
                        cleaned["reorder_level"],
                    ],
                )
            messages.success(request, "Product inserted into Oracle.")
            return redirect("add_product")
    else:
        form = ProductForm()

    return render(request, "products/add_product.html", {"form": form})


def product_list(request):
    products = Product.objects.select_related("category", "brand").order_by("product_id")
    return render(request, "products/product_list.html", {"products": products})