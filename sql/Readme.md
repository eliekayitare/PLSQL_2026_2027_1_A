# AgriRain Sentinel

**A dry-spell and flood early-warning and planting advisory system for Rwandan farmers.**

INSY 8311 Database Development with PL/SQL, final project
Name: **Justine Umutoniwase**, ID **28782**


## 1. The problem

Most Rwandan smallholder farmers depend on rain. They choose when and what to plant without local rainfall history, and a dry spell or heavy rain during an important crop stage is noticed only after the harvest is lost. Cooperatives have no single place to compare districts.

AgriRain Sentinel stores daily rainfall per district, predicts the rain of the coming seasons, and tells farmers **which crops fit the expected rain in their district and season**. It also raises dry-spell, flood and below-prediction alerts. It is a risk-and-decision system, not a weather app.

## 2. Users and roles

| Role | Can do |
|---|---|
| **Farmer** | See rainfall, alerts and crop advice for **their own district only**; record their crops |
| **Cooperative officer** | Compare districts, generate crop advice, view alerts |
| **Admin** | Load and clean data, add or fix readings, save predictions, manage users and crop thresholds, read the audit history |

Permissions are stored as data in `role_permissions` and checked in PL/SQL by `security_pkg.check_access` before every action.

## 3. Real data

- **Source:** [Open-Meteo Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api), free and public
- **Contents:** daily precipitation (mm), maximum and minimum temperature (°C) for 6 districts: Kigali, Musanze, Huye, Rubavu, Nyagatare, Rwamagana
- **Period:** 1 January 2016 to 31 December 2025
- **Size:** 6 districts x 3,653 days = **21,918 rows** (clean download)

The clean download is kept in `data_source/agrirain_clean_original.csv`. As allowed by the lecturer, a repeatable script (`data_source/make_messy.py`) added realistic problems, logged row by row in `data_source/agrirain_messy_log.csv`. The file loaded into Oracle is `data/agrirain_raw.csv` (**22,068 rows**).

| Problem in the file | How PL/SQL handles it |
|---|---|
| District names instead of ids (`kigali`, ` KIGALI `) | Fixed: mapped to the district |
| Unknown or empty district (`Muhanga`, `9`) | Rejected |
| Dates as `18/01/2016`, `2016/01/18`, `18-01-2016` | Fixed: converted to a date |
| Bad dates (`unknown`, `2016-13-45`) and future dates | Rejected (future date = rule R4) |
| Units in the rain value (`0.24in`, `0.5cm`, `5.1 mm`, `"5,1"`) | Fixed: converted to mm |
| Negative rain and fake values (`-999`, `999.9`) | Rejected (rule R4 / outlier above 300 mm) |
| Temperatures in °F, max and min swapped | Fixed |
| Missing values (`NA`, `null`, `-`, empty) | Kept as **missing**, never invented (used by rule R7) |
| Duplicate district and date | First kept, copies rejected |

## 4. Load result

```
Rows read     : 22068
Rows loaded   : 21728   (clean 20754, fixed 850, missing 124)
Rows rejected : 340
   Duplicate district and date        : 149
   Negative rainfall, rule R4         : 87
   Future date, rule R4               : 25
   Rainfall outlier above 300 mm      : 23
   Bad date format                    : 21
   Unknown district                   : 17
   Missing date                       : 10
   Missing district                   : 8
Check         : 22068 = 21728 + 340
```

The load uses an **external table** (`ext_rainfall`, no row can fail on entry), a **staging table**, **BULK COLLECT LIMIT 1000** and **FORALL**. Every rejected row is kept in `rejected_rows` with its raw text and reason.

![Load report](screenshots/05_load_report.png)

## 5. Database design

18 tables with primary keys, foreign keys, unique and check constraints:

| Group | Tables |
|---|---|
| Access | `roles`, `app_users`, `role_permissions`, `cooperatives` |
| Places and crops | `districts`, `seasons`, `crops`, `crop_season_needs`, `farmer_crops` |
| Loading | `load_runs`, `stg_rainfall`, `rejected_rows` |
| Core fact | `rainfall_readings` |
| Outputs | `predictions`, `prediction_tests`, `crop_recommendations`, `alerts` |
| History | `audit_log` |



`sql/02_verify_design.sql` counts the keys and rules of every table in one query.

## 6. Business rules (all enforced in PL/SQL)

| Rule | Where it is enforced |
|---|---|
| **R1** Only an active user can perform any action | `security_pkg.check_access` |
| **R2** Only an admin can load, change or delete weather data | `security_pkg.check_access` + `role_permissions` |
| **R3** A farmer sees only the data and advice of their own district | `security_pkg.check_district` |
| **R4** Rainfall cannot be negative and a date cannot be in the future | `actions_pkg`, `load_pkg` |
| **R5** Drought alert when a dry spell reaches a crop's limit | trigger `trg_readings_drought` |
| **R6** Flood alert when daily rain exceeds the limit | trigger `trg_readings_flood` |
| **R7** No advice for a district with missing data for the period | `recommend_pkg` |
| **R8** Every important change is recorded (who, what, when) | audit triggers + `audit_pkg` |

All limits are **constants in `rules_pkg`** (for example `c_risky_margin_pct := 15`), and every rule has its own **custom exception** with a clear message (`-20001` to `-20012`).



## 7. Triggers

| Trigger | Fires on | Automatic action |
|---|---|---|
| `trg_readings_season` | insert of a reading | fills season and season year from the date |
| `trg_readings_flood` | insert/update of rain | flood alert (R6) |
| `trg_readings_drought` (compound) | insert/update of rain | counts the dry spell and creates a drought alert per crop (R5) |
| `trg_readings_vs_prediction` (compound) | last day of a month | alert when the month's rain is below 50% of the prediction |
| `trg_predictions_recommend` (statement) | insert/update of predictions | rebuilds all crop recommendations |
| `trg_audit_load_runs` | end of a load | logs the load and its counts |
| `trg_audit_readings`, `trg_audit_users`, `trg_audit_crop_needs`, `trg_audit_farmer_crops` | changes | audit history (R8) |

The audit stores the **application user** (for example `admin_justine`), not only the Oracle schema user.

## 8. Prediction

Two methods were compared on the **same 12 months of 2025** for all 6 districts, each trained only on 2016-2024:

| Method | Average error per month |
|---|---|
| **Seasonal average** (same month, all past years) | **31.3 mm** (winner) |
| Linear regression (trend of that month over the years) | 42.3 mm |

The winner predicts 2026 and 2027, the predictions are saved in Oracle (`predictions`), and a trigger turns them into **252 crop recommendations** by comparing the predicted rain of each season's growing window with the FAO crop water ranges.


## 9. Answers to the proposal questions

| Question | View |
|---|---|
| Q1 Lowest and highest rainfall per season | `v_season_rainfall` |
| Q2 Best planting month for a crop in my district | `v_best_planting_month`, `v_crop_recommendations` |
| Q3 Drought and flood alerts per district per year | `v_alerts_per_year` |
| Q4 Is rainfall getting better or worse | `v_yearly_rainfall`, `v_rainfall_trend` |
| Q5 Expected rain next month and districts at risk | `v_next_month_forecast` |
| Q6 Crops and districts with the highest dry-spell risk | `v_dry_spell_risk` |


### Three findings

1. **Rubavu receives 2.3 times more rain per year than Nyagatare** (1,652 mm vs 714 mm). One national planting calendar cannot work; advice must be district by district.
2. **Rice is the crop most exposed to dry spells in all 6 districts**, because it tolerates only 7 dry days. The worst case is **Nyagatare, with 2.91 drought alerts per Season A**.
3. **Huye got wetter by about 40 mm per year while Musanze got drier by about 20 mm per year** (2016-2025, a tendency over 10 years). Advice must be recalculated every season.

Extra: beans are the safest rain-fed crop, recommended in 8 of 12 district-seasons for 2026.

## 10. Ask the system (local AI)

- Model: **Ollama `llama3.2:3b`**, running locally and free
- Oracle user **`agrirain_ai`** has **SELECT on 15 views only**: no tables, no changes, and no user or audit data
- Step 1: the model picks the one or two views that can answer (or "none"). Step 2: Python reads them with parameterised queries, filtered by district, crop, season, year, month or date. Step 3: the model answers using only those rows, and the page shows which data it was based on.
- A question outside the data (prices, courses, news) returns **"I don't have that data in AgriRain Sentinel."**



## 11. User interface

A Flask website (`app/`) with **no business rules**: every page calls one PL/SQL procedure or function and shows the PL/SQL message or error exactly as Oracle wrote it. All pages are visible to everyone on purpose, so the database security can be seen working.




