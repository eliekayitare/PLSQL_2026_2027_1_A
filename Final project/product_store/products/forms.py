from decimal import Decimal
from django import forms
from .models import Product

INPUT_STYLE = (
    "width: 100%; box-sizing: border-box; padding: 11px 14px; "
    "border: 1.5px solid #cbd5e1; border-radius: 8px; font-size: 14px; "
    "font-family: Arial, sans-serif; background-color: #f8fafc; "
    "color: #0f172a; outline: none;"
)


class ProductForm(forms.ModelForm):
    class Meta:
        model = Product
        fields = ["name", "category", "brand", "price", "stock_qty", "reorder_level"]
        widgets = {
            "name": forms.TextInput(
                attrs={
                    "style": INPUT_STYLE,
                    "placeholder": "e.g. Wireless Mouse",
                }
            ),
            "category": forms.Select(
                attrs={
                    "style": INPUT_STYLE + " cursor: pointer;",
                }
            ),
            "brand": forms.Select(
                attrs={
                    "style": INPUT_STYLE + " cursor: pointer;",
                }
            ),
            "price": forms.NumberInput(
                attrs={
                    "style": INPUT_STYLE,
                    "step": "0.01",
                    "min": "0.01",
                    "placeholder": "0.00",
                }
            ),
            "stock_qty": forms.NumberInput(
                attrs={
                    "style": INPUT_STYLE,
                    "min": "0",
                    "placeholder": "0",
                }
            ),
            "reorder_level": forms.NumberInput(
                attrs={
                    "style": INPUT_STYLE,
                    "min": "0",
                    "placeholder": "10",
                }
            ),
        }

    def clean_price(self):
        price = self.cleaned_data["price"]
        if price <= Decimal("0"):
            raise forms.ValidationError("Price must be greater than 0.")
        return price

    def clean_stock_qty(self):
        stock_qty = self.cleaned_data["stock_qty"]
        if stock_qty < 0:
            raise forms.ValidationError("Stock quantity cannot be negative.")
        return stock_qty

    def clean_reorder_level(self):
        reorder_level = self.cleaned_data["reorder_level"]
        if reorder_level < 0:
            raise forms.ValidationError("Reorder level cannot be negative.")
        return reorder_level