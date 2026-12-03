-- ============================================================================
-- AgriHub Rwanda - Core PL/SQL Business Logic Packages
-- Student: Eric Kayihura ID: 29719
-- ============================================================================

-- 1. AGRONOMY PACKAGE: Soil Acidity Gate (pH < 5.5) & Pesticide Safety
CREATE OR REPLACE PACKAGE agrihub_agronomy_pkg AS
    FUNCTION fn_is_soil_acidic(p_plot_id IN NUMBER) RETURN CHAR;

    PROCEDURE pr_record_soil_test(
        p_plot_id      IN NUMBER,
        p_test_date    IN DATE,
        p_soil_ph      IN NUMBER,
        p_lime_applied IN CHAR DEFAULT 'N',
        p_lime_qty_kg  IN NUMBER DEFAULT 0
    );

    PROCEDURE pr_log_pesticide(
        p_plot_id          IN NUMBER,
        p_pesticide_name   IN VARCHAR2,
        p_dose             IN NUMBER,
        p_max_safe_dose    IN NUMBER,
        p_application_date IN DATE,
        p_pre_harvest_days IN NUMBER,
        p_cost_rwf         IN NUMBER,
        p_household_id     IN NUMBER,
        p_season_label     IN VARCHAR2 DEFAULT '2026_A'
    );
END agrihub_agronomy_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrihub_agronomy_pkg AS

    FUNCTION fn_is_soil_acidic(p_plot_id IN NUMBER) RETURN CHAR IS
        v_ph soil_tests.soil_ph%TYPE;
    BEGIN
        SELECT soil_ph
          INTO v_ph
          FROM (
              SELECT soil_ph
                FROM soil_tests
               WHERE plot_id = p_plot_id
               ORDER BY test_date DESC, soil_test_id DESC
          )
         WHERE ROWNUM = 1;

        IF v_ph < 5.5 THEN
            RETURN 'Y';
        ELSE
            RETURN 'N';
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'U';
    END fn_is_soil_acidic;

    PROCEDURE pr_record_soil_test(
        p_plot_id      IN NUMBER,
        p_test_date    IN DATE,
        p_soil_ph      IN NUMBER,
        p_lime_applied IN CHAR DEFAULT 'N',
        p_lime_qty_kg  IN NUMBER DEFAULT 0
    ) IS
        v_test_id soil_tests.soil_test_id%TYPE;
    BEGIN
        INSERT INTO soil_tests (plot_id, test_date, soil_ph, lime_applied, lime_qty_kg)
        VALUES (p_plot_id, p_test_date, p_soil_ph, UPPER(p_lime_applied), NVL(p_lime_qty_kg, 0))
        RETURNING soil_test_id INTO v_test_id;

        IF p_soil_ph < 5.5 AND UPPER(p_lime_applied) = 'N' THEN
            INSERT INTO audit_log (table_name, action_type, status, details)
            VALUES (
                'SOIL_TESTS',
                'SOIL_ACIDITY_ALERT',
                'FLAGGED',
                'Soil test #' || v_test_id || ' on plot ' || p_plot_id || ' shows acidic soil (pH ' || p_soil_ph || ' < 5.5). Lime application advised.'
            );
        END IF;
    END pr_record_soil_test;

    PROCEDURE pr_log_pesticide(
        p_plot_id          IN NUMBER,
        p_pesticide_name   IN VARCHAR2,
        p_dose             IN NUMBER,
        p_max_safe_dose    IN NUMBER,
        p_application_date IN DATE,
        p_pre_harvest_days IN NUMBER,
        p_cost_rwf         IN NUMBER,
        p_household_id     IN NUMBER,
        p_season_label     IN VARCHAR2 DEFAULT '2026_A'
    ) IS
        v_app_id pesticide_applications.pest_app_id%TYPE;
    BEGIN
        IF p_dose > p_max_safe_dose THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'SAFETY VIOLATION: Pesticide dose (' || p_dose || ') exceeds maximum safe limit (' || p_max_safe_dose || ').'
            );
        END IF;

        INSERT INTO pesticide_applications (
            plot_id, pesticide_name, dose_liters_or_kg, max_safe_dose,
            application_date, pre_harvest_days, cost_rwf
        ) VALUES (
            p_plot_id, p_pesticide_name, p_dose, p_max_safe_dose,
            p_application_date, p_pre_harvest_days, NVL(p_cost_rwf, 0)
        ) RETURNING pest_app_id INTO v_app_id;

        IF NVL(p_cost_rwf, 0) > 0 THEN
            INSERT INTO farm_finances (household_id, season_label, entry_type, category, amount_rwf, recorded_date)
            VALUES (p_household_id, p_season_label, 'EXPENSE', 'PESTICIDE_PURCHASE', p_cost_rwf, p_application_date);
        END IF;
    END pr_log_pesticide;

END agrihub_agronomy_pkg;
/

-- 2. HARVEST & RWF FINANCE PACKAGE: 13.0% Moisture Ceiling & RWF Ledger
CREATE OR REPLACE PACKAGE agrihub_harvest_finance_pkg AS
    FUNCTION fn_check_moisture_safe(p_moisture_pct IN NUMBER) RETURN VARCHAR2;

    FUNCTION fn_seasonal_profit_rwf(
        p_household_id IN NUMBER,
        p_season_label IN VARCHAR2
    ) RETURN NUMBER;

    PROCEDURE pr_record_harvest_sale(
        p_household_id     IN NUMBER,
        p_plot_id          IN NUMBER,
        p_crop_name_en     IN VARCHAR2,
        p_crop_name_rw     IN VARCHAR2,
        p_harvest_date     IN DATE,
        p_produced_kg      IN NUMBER,
        p_sold_kg          IN NUMBER,
        p_price_per_kg_rwf IN NUMBER,
        p_stored_kg        IN NUMBER,
        p_moisture_pct     IN NUMBER,
        p_storage_facility IN VARCHAR2,
        p_season_label     IN VARCHAR2 DEFAULT '2026_A'
    );
END agrihub_harvest_finance_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrihub_harvest_finance_pkg AS

    FUNCTION fn_check_moisture_safe(p_moisture_pct IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_moisture_pct <= 13.0 THEN
            RETURN 'SAFE';
        ELSE
            RETURN 'HIGH_MOISTURE_RISK';
        END IF;
    END fn_check_moisture_safe;

    FUNCTION fn_seasonal_profit_rwf(
        p_household_id IN NUMBER,
        p_season_label IN VARCHAR2
    ) RETURN NUMBER IS
        v_revenue NUMBER(14,2) := 0;
        v_expense NUMBER(14,2) := 0;
    BEGIN
        SELECT NVL(SUM(CASE WHEN entry_type = 'REVENUE' THEN amount_rwf ELSE 0 END), 0),
               NVL(SUM(CASE WHEN entry_type = 'EXPENSE' THEN amount_rwf ELSE 0 END), 0)
          INTO v_revenue, v_expense
          FROM farm_finances
         WHERE household_id = p_household_id
           AND season_label = p_season_label;

        RETURN v_revenue - v_expense;
    END fn_seasonal_profit_rwf;

    PROCEDURE pr_record_harvest_sale(
        p_household_id     IN NUMBER,
        p_plot_id          IN NUMBER,
        p_crop_name_en     IN VARCHAR2,
        p_crop_name_rw     IN VARCHAR2,
        p_harvest_date     IN DATE,
        p_produced_kg      IN NUMBER,
        p_sold_kg          IN NUMBER,
        p_price_per_kg_rwf IN NUMBER,
        p_stored_kg        IN NUMBER,
        p_moisture_pct     IN NUMBER,
        p_storage_facility IN VARCHAR2,
        p_season_label     IN VARCHAR2 DEFAULT '2026_A'
    ) IS
        v_status      VARCHAR2(20);
        v_revenue_rwf NUMBER(14,2);
    BEGIN
        IF p_sold_kg + p_stored_kg > p_produced_kg THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'INVENTORY ERROR: Sold + stored kg exceeds total produced kg (' || p_produced_kg || ' kg).'
            );
        END IF;

        IF p_moisture_pct > 13.0 AND p_stored_kg > 0 THEN
            v_status := 'REJECTED_MOISTURE';
            RAISE_APPLICATION_ERROR(
                -20003,
                'STORAGE REJECTED: Grain moisture (' || p_moisture_pct || '%) exceeds safe ceiling of 13.0%. Dry grain before storage.'
            );
        ELSE
            v_status := 'APPROVED';
        END IF;

        INSERT INTO harvest_records (
            household_id, plot_id, crop_name_en, crop_name_rw, harvest_date,
            produced_kg, sold_kg, price_per_kg_rwf, stored_kg, post_harvest_loss_kg,
            moisture_pct, storage_facility, storage_status
        ) VALUES (
            p_household_id, p_plot_id, p_crop_name_en, p_crop_name_rw, p_harvest_date,
            p_produced_kg, p_sold_kg, p_price_per_kg_rwf, p_stored_kg, 0,
            p_moisture_pct, p_storage_facility, v_status
        );

        v_revenue_rwf := ROUND(p_sold_kg * p_price_per_kg_rwf, 2);
        IF v_revenue_rwf > 0 THEN
            INSERT INTO farm_finances (household_id, season_label, entry_type, category, amount_rwf, recorded_date)
            VALUES (p_household_id, p_season_label, 'REVENUE', 'CROP_SALE_' || UPPER(SUBSTR(p_crop_name_en, 1, 25)), v_revenue_rwf, p_harvest_date);
        END IF;
    END pr_record_harvest_sale;

END agrihub_harvest_finance_pkg;
/

-- 3. CLIMATE & DRY-SPELL ALERT PACKAGE
CREATE OR REPLACE PACKAGE agrihub_climate_pkg AS
    PROCEDURE pr_evaluate_dry_spell(
        p_ref_date         IN DATE DEFAULT DATE '2025-12-31',
        p_window_days      IN NUMBER DEFAULT 10,
        p_dry_threshold_mm IN NUMBER DEFAULT 12.0,
        p_alerts_created   OUT NUMBER
    );
END agrihub_climate_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrihub_climate_pkg AS

    PROCEDURE pr_evaluate_dry_spell(
        p_ref_date         IN DATE DEFAULT DATE '2025-12-31',
        p_window_days      IN NUMBER DEFAULT 10,
        p_dry_threshold_mm IN NUMBER DEFAULT 12.0,
        p_alerts_created   OUT NUMBER
    ) IS
        v_total_rain NUMBER(10,2) := 0;
        v_count      NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(precipitation_mm), 0)
          INTO v_total_rain
          FROM weather_observations
         WHERE obs_date BETWEEN (p_ref_date - p_window_days + 1) AND p_ref_date;

        IF v_total_rain < p_dry_threshold_mm THEN
            FOR r IN (
                SELECT plot_id, primary_crop_a
                  FROM farm_plots
                 WHERE NVL(irrigation_practiced, 'No') = 'No'
                   AND ROWNUM <= 25
            ) LOOP
                INSERT INTO irrigation_alerts (
                    plot_id, alert_date, dry_spell_days, severity_level, alert_message, acknowledged
                ) VALUES (
                    r.plot_id,
                    p_ref_date,
                    p_window_days,
                    CASE WHEN v_total_rain < 5 THEN 'CRITICAL' ELSE 'WARNING' END,
                    'Dry spell detected (' || v_total_rain || ' mm rain over ' || p_window_days || ' days). Supplemental irrigation advised for ' || NVL(r.primary_crop_a, 'crops') || '.',
                    'N'
                );
                v_count := v_count + 1;
            END LOOP;
        END IF;

        p_alerts_created := v_count;
    END pr_evaluate_dry_spell;

END agrihub_climate_pkg;
/
