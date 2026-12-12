# Olist Online Shop

An online shop and marketplace delivery-monitoring system built with Oracle, PL/SQL, Python and Flask.

**Developer:** AHISHAKIYE Levis (ID 27972), Adventist University of Central Africa

## Features

- **Shop:** product search, cart and order tracking, in English, French and Kinyarwanda
- **Admin:** customers, orders, stock, inventory report and seller reviews
- **Database rules:** late-delivery detection, seller penalties, review flags and audit log
- **Reports:** delivery and penalty views, charts, late-delivery forecast and simple questions about the data

## Requirements

- Oracle Database XE (service `localhost:1521/XEPDB1`, schema `shop_user`)
- SQL Developer
- Python 3 with the packages in `requirements.txt`
- Olist CSV files
- Ollama with `llama3.2:1b` (only for `06_ask_data.py`)

```bash
pip install -r requirements.txt
```

## Project files

| File | Purpose |
|---|---|
| `01_schema.sql` | Tables and constraints |
| `02_order_items.py` | Imports order items into staging |
| `02_import_order_reviews.py` | Imports reviews into staging |
| `02_data_load.sql` | Checks row counts and rejected rows |
| `03_delivery_rules.sql` | Late deliveries, penalties and review flags |
| `04_access_and_audit.sql` | Roles, procedures, triggers and audit |
| `05_reporting.sql` | Report views |
| `05_charts.py` | Charts, saved in `charts/` |
| `05_forecast.py` | Forecast, saved in `forecast_backtest.csv` |
| `06_ask_data.py` | Questions about the reports |
| `07_sql_developer_interface.sql` | Seller review console |
| `07_project_demo.ipynb` | Demo notebook |
| `08_website.py`, `templates/`, `static/` | Website |
| `08_website_accounts.sql` | Login table |
| `09_shop_orders.sql` | Shop catalog and orders |
| `10_inventory_reports.sql` | Registration, stock history and inventory report |
| `11_more_products.sql` | Extra demo products |

## Setting up a new database

1. Run `01_schema.sql`.
2. Load the Olist data (see the note below).
3. Run `03_delivery_rules.sql`. It asks for the daily penalty fee in BRL.
4. Run `04_access_and_audit.sql`, `05_reporting.sql` and `07_sql_developer_interface.sql`.
5. Run `08_website_accounts.sql`, `09_shop_orders.sql` and `10_inventory_reports.sql`, once each.
6. Optional: run `11_more_products.sql`.

**Data loading note:** the script that creates the staging tables, `LOAD_REJECTS` and `PKG_LOAD` is not included in this folder. It is needed before step 2 can be completed. Also check the CSV file paths inside the two Python import scripts.

## Running the website

```bash
python 08_website.py check-setup
python 08_website.py set-password demo_admin
python 08_website.py
```

Then open http://127.0.0.1:5001. Each command asks for the Oracle password of `shop_user`.

## Running the reports

```bash
python 05_charts.py
python 05_forecast.py
python 06_ask_data.py
```

## Known issue

In the developer's existing database, `WEB_STOCK_MOVEMENTS` uses the columns `MOVEMENT_TYPE` and `QUANTITY`, while `10_inventory_reports.sql` in this folder uses `direction` and `units`. Do not run this version of script 10 on that database.
