# Data Cleaning Decisions

**Project:** Export Diversification in Rwanda: Tracking Trade Results, 2014–2025
**Data:** UN Comtrade, Rwanda as reporter, goods, annual, HS 4-digit, exports (X), imports (M) and re-exports (RX), all partners, 2014–2025
**Raw files:** `comtrade_2014_2016.csv`, `comtrade_2017_2019.csv`, `comtrade_2020_2022.csv`, `comtrade_2023_2025.csv` (242,014 rows, 47 columns)

## How the data was cleaned

1. The 4 CSV files are read, unchanged, through the external staging table `STG_COMTRADE_EXT` (`03_create_staging.sql`). All 47 columns are kept as text, so no row is lost before it is checked.
2. The problems below were found with SQL queries on the staging table (`05_profile_staging.sql`, checks P1–P12).
3. The PL/SQL package `LOAD_PKG` (`06_access_and_load_pkg.sql`) applies the decisions below while moving the data into the project tables. It checks every row, keeps any bad row in `REJECTED_ROWS` with its reason, and records the result in `LOAD_BATCHES`.

## Problems found and decisions

| # | Problem | Evidence (check) | Decision | Why |
|---|---|---|---|---|
| 1 | "World" rows mixed with partner rows | P5: 29,227 rows with partner code 0 ("World") | Stored separately in `WORLD_TOTALS`, never in `TRADE_RECORDS` | "World" is the total of all partners, not a country. Counting it as a partner would double every total (business rule 2). |
| 2 | Partner rows and World totals differ by a few cents | P6: largest difference 0.07 US$ across all 36 year/flow totals | A difference of up to **1 US$** counts as a match; anything larger is flagged | The differences come from rounding in the source, not from missing data. |
| 3 | Columns that never change | P7: 12 columns with only one value (type, frequency, reporter, second partner, customs procedure, transport mode, mode of supply, aggregation level, gross weight, alt-quantity estimate flag, "is reported", "is aggregate") | Not loaded | They carry no information. They are fixed by how the data was downloaded: goods, annual, reporter Rwanda, all customs procedures, all transport modes. |
| 4 | "N/A" used as a quantity unit | P8: 47,899 rows with unit code -1 ("N/A"); their quantity is always 0 | Unit and quantity stored as **NULL**; the same for the alternative quantity | "Not reported" is not the same as zero. Storing 0 would wrongly mean "nothing was traded". |
| 5 | Quantities in different units | P8: 11 real units (kg, units, litres, m², m³, carats, 1000 kWh, …) | Units stored in `QUANTITY_UNITS`; quantities are never added across units; **trade value in US$** is the common measure for all answers | Kilograms, litres and carats cannot be added together. The trade value is present in every row. |
| 6 | Product names change between HS versions | P9: 66 product codes have more than one name. HS 2012 (H4) is used for 2014–2017 and 2019–2022, HS 2017 (H5) for 2018, HS 2022 (H6) for 2023–2025 | Each name is stored with its version in `PRODUCT_DESCRIPTIONS` (key = product code + HS version) | A product's name depends on both the code and the version used that year. |
| 7 | Zero and missing net weight | P11: 1,517 rows with 0 kg, 873 rows with no weight | **0 kg is treated as missing (NULL)** | Goods with a trade value cannot weigh 0 kg, so 0 means "not reported". |
| 8 | CIF and FOB values reported as 0 | P12: 32,729 imports with FOB 0; 10,764 exports and re-exports with CIF 0 | Stored as **NULL** | 0 here means "not reported". The trade value (`primaryValue`) is always present and is used instead. |
| 9 | Estimate flags written as text | P3, P11: values `true` / `false`; 58,576 estimated quantities, 4,538 estimated weights | Converted to **Y / N** and kept | Matches the Y/N style used in the database. Estimated values are kept, but labelled, so answers can say when weight or quantity is an estimate. |
| 10 | Very small trade values | P10: 426 rows under 1 US$ (smallest 0.001 US$) | **Kept** | They are real reported trade and barely affect any total. Deleting real data needs a stronger reason. |
| 11 | Very large values (possible outliers) | P10: largest row is gold (HS 7108) exported to the United Arab Emirates, US$1,507,932,775 in 2024 | **Kept** | It is real, not an error: gold was Rwanda's top export in 2023–2025. It is one of the project's findings. |
| 12 | Values with 3 decimals | Values such as `1541754942.022` (up to 3 decimals) | Money columns store 3 decimals | Keeps the exact source values, so the rule 2 check compares exact totals. |
| 13 | Wrong formats, missing key values, duplicates | P2, P3, P4: none found | Every row is still checked during the load (year 2014–2025, flow X/M/RX, numeric partner, 4-digit product, valid HS version, numeric non-negative value, numeric weight and quantity) | The checks protect the database; with clean files they simply reject nothing. |
| 14 | Continent not in the data | Comtrade gives no continent for partners | 6 continents typed in; each of the 224 partners assigned by ISO code using the UN M49 regions (`08_continents.sql`). "Other Asia, nes" placed in Asia | Needed for question 6 (Africa vs the rest of the world). |

## Load result (batch 1)

| | |
|---|---|
| Loaded by | `dbmanager` (database manager) |
| Date | 22 Nov 2026, 18:22:37 – 18:24:04 |
| Status | COMPLETED |
| Rows read | 242,014 |
| Rows loaded | 242,014 (212,787 into `TRADE_RECORDS`, 29,227 into `WORLD_TOTALS`) |
| Rows rejected | 0 |
| Rule 2 mismatches | 0 of 36 year/flow totals (largest difference 0.07 US$) |

Tables filled from the data: 224 countries, 1,222 products, 3,494 product names (one per product per HS version), 11 quantity units, 12 periods, 3 flow types, 3 HS versions.
