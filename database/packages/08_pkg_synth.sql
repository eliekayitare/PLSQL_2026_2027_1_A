-- SYNTHETIC operational data generator. Every generated row has is_synthetic = 'Y'.
-- Real data: UNHCR aggregates only. Beneficiaries, requests, referrals etc. are NOT real people.
CREATE OR REPLACE PACKAGE pkg_synth AS
  PROCEDURE generate(p_households IN NUMBER DEFAULT 300, p_seed IN NUMBER DEFAULT 42);
END pkg_synth;
/
CREATE OR REPLACE PACKAGE BODY pkg_synth AS

  FUNCTION rnd(p_lo NUMBER, p_hi NUMBER) RETURN NUMBER IS
  BEGIN RETURN TRUNC(DBMS_RANDOM.VALUE(p_lo, p_hi + 1)); END;

  PROCEDURE generate(p_households IN NUMBER DEFAULT 300, p_seed IN NUMBER DEFAULT 42) IS
    TYPE t_ids IS TABLE OF NUMBER;
    l_loc t_ids; l_prog t_ids; l_soc t_ids; l_hlt t_ids; l_fac t_ids;
    l_admin NUMBER; l_hh NUMBER; l_ben NUMBER; l_req NUMBER; l_dist NUMBER; l_need NUMBER; l_refid NUMBER;
    l_date DATE; l_cat NUMBER; l_progid NUMBER; l_locid NUMBER; l_unit NUMBER;
    l_status VARCHAR2(10);
    l_n_ben NUMBER; l_size NUMBER; l_sex CHAR(1); l_birth NUMBER; l_vuln VARCHAR2(10); l_urg VARCHAR2(10); l_qty NUMBER; l_sev VARCHAR2(10); l_out VARCHAR2(20);
    l_fid NUMBER; l_hhcode VARCHAR2(20); l_name VARCHAR2(200); l_cnt NUMBER; l_ltype VARCHAR2(20); l_org NUMBER; l_orgid NUMBER; l_period VARCHAR2(7); l_hcat NUMBER; l_part NUMBER; l_acat NUMBER;
  BEGIN
    pkg_security.begin_system_job('SYNTHETIC_GENERATOR');
    DBMS_RANDOM.SEED(p_seed);
    EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert DISABLE';   -- run once at the end instead of per statement

    SELECT MIN(user_id) INTO l_admin FROM users_account;
    IF l_admin IS NULL THEN RAISE_APPLICATION_ERROR(-20009, 'Create demo users first (03_seed_demo_users.sql).'); END IF;

    -- Locations (2 per region), one clinic per location, two APPROVED programmes per organisation (plain PL/SQL, idempotent)
    FOR r IN (SELECT region_id, region_name FROM regions) LOOP
      FOR k IN 1 .. 2 LOOP
        l_name := 'Site ' || CHR(64 + k) || ' - ' || r.region_name;
        IF k = 1 THEN l_ltype := 'CAMP'; ELSE l_ltype := 'SETTLEMENT'; END IF;
        SELECT COUNT(*) INTO l_cnt FROM service_locations WHERE region_id = r.region_id AND location_name = l_name;
        IF l_cnt = 0 THEN
          INSERT INTO service_locations (location_name, region_id, location_type) VALUES (l_name, r.region_id, l_ltype);
        END IF;
      END LOOP;
    END LOOP;

    SELECT MIN(org_id) INTO l_org FROM organisations;
    FOR sl IN (SELECT location_id, location_name FROM service_locations) LOOP
      SELECT COUNT(*) INTO l_cnt FROM medical_facilities WHERE location_id = sl.location_id;
      IF l_cnt = 0 THEN
        l_name := SUBSTR('Clinic ' || sl.location_name, 1, 160);
        INSERT INTO medical_facilities (facility_name, location_id, org_id, facility_type, bed_capacity)
        VALUES (l_name, sl.location_id, l_org, 'CLINIC', 20);
      END IF;
    END LOOP;

    FOR o IN (SELECT org_id, org_name FROM organisations) LOOP
      FOR k IN 1 .. 2 LOOP
        l_name := SUBSTR('Demo Programme ' || k || ' (' || o.org_name || ')', 1, 160);
        SELECT COUNT(*) INTO l_cnt FROM programmes WHERE org_id = o.org_id AND programme_name = l_name;
        IF l_cnt = 0 THEN
          INSERT INTO programmes (org_id, programme_name, status, start_date) VALUES (o.org_id, l_name, 'APPROVED', DATE '2023-01-01');
        END IF;
      END LOOP;
    END LOOP;

    SELECT location_id BULK COLLECT INTO l_loc  FROM service_locations WHERE is_active = 'Y';
    SELECT programme_id BULK COLLECT INTO l_prog FROM programmes WHERE status = 'APPROVED';
    SELECT category_id BULK COLLECT INTO l_soc  FROM assistance_categories WHERE pillar = 'SOCIAL';
    SELECT category_id BULK COLLECT INTO l_hlt  FROM assistance_categories WHERE pillar = 'HEALTH';
    SELECT facility_id BULK COLLECT INTO l_fac  FROM medical_facilities;
    SELECT unit_id INTO l_unit FROM measurement_units WHERE unit_code = 'KIT';

    FOR h IN 1 .. p_households LOOP
      l_locid := l_loc(rnd(1, l_loc.COUNT));
      l_hhcode := 'HH' || SUBSTR(RAWTOHEX(SYS_GUID()), 1, 14); l_size := rnd(1, 9);   -- globally unique code, safe on re-runs
      INSERT INTO households (household_code, location_id, household_size) VALUES (l_hhcode, l_locid, l_size)
      RETURNING household_id INTO l_hh;
      l_n_ben := rnd(1, 4);
      FOR b IN 1 .. l_n_ben LOOP
        l_sex := CASE rnd(0,2) WHEN 0 THEN 'F' WHEN 1 THEN 'M' ELSE 'U' END; l_birth := rnd(1950, 2024);
        l_vuln := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'MEDIUM' WHEN 2 THEN 'HIGH' ELSE 'CRITICAL' END;
        INSERT INTO beneficiaries (beneficiary_code, household_id, sex, birth_year, vulnerability)
        VALUES ('B' || LPAD(TO_CHAR(l_hh * 10 + b), 8, '0'), l_hh, l_sex, l_birth, l_vuln)
        RETURNING beneficiary_id INTO l_ben;

        -- 1-3 social requests spread over the last 36 months
        FOR q IN 1 .. rnd(1, 3) LOOP
          l_date   := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -rnd(0, 35)) + rnd(0, 27);
          IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
          l_cat    := l_soc(rnd(1, l_soc.COUNT));
          l_progid := l_prog(rnd(1, l_prog.COUNT));
          l_urg := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'NORMAL' WHEN 2 THEN 'HIGH' ELSE 'URGENT' END;
          l_period := TO_CHAR(l_date, 'YYYY-MM');
          INSERT INTO assistance_requests (beneficiary_id, category_id, programme_id, location_id, request_date, period_code, urgency, created_by)
          VALUES (l_ben, l_cat, l_progid, l_locid, l_date, l_period, l_urg, l_admin)
          RETURNING request_id INTO l_req;
          IF DBMS_RANDOM.VALUE < 0.6 THEN                       -- ~60% get assistance (trigger sets ADDRESSED)
            l_qty := rnd(1, 10);
            SELECT org_id INTO l_orgid FROM programmes WHERE programme_id = l_progid;
            BEGIN
              INSERT INTO assistance_distributions (request_id, beneficiary_id, category_id, programme_id, org_id, location_id,
                                                    period_code, quantity, unit_id, distribution_date, recorded_by)
              VALUES (l_req, l_ben, l_cat, l_progid, l_orgid, l_locid, l_period, l_qty, l_unit, l_date, l_admin);
            EXCEPTION WHEN OTHERS THEN
              IF SQLCODE IN (-1, -20005) THEN NULL;             -- natural duplicate: correctly blocked (Rule 5)
              ELSE RAISE; END IF;
            END;
          END IF;
        END LOOP;

        -- ~35% of beneficiaries have a health need; ~50% of those are referred; ~60% of referrals closed
        IF DBMS_RANDOM.VALUE < 0.35 THEN
          l_date := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -rnd(0, 35)) + rnd(0, 27);
          IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
          l_hcat := l_hlt(rnd(1, l_hlt.COUNT));
          l_sev := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'MEDIUM' WHEN 2 THEN 'HIGH' ELSE 'CRITICAL' END;
          INSERT INTO health_needs (beneficiary_id, category_id, location_id, severity, clinical_note, recorded_by, recorded_on)
          VALUES (l_ben, l_hcat, l_locid, l_sev, 'SYNTHETIC note', l_admin, l_date) RETURNING need_id INTO l_need;
          IF DBMS_RANDOM.VALUE < 0.5 THEN
            l_fid := l_fac(rnd(1, l_fac.COUNT));
            INSERT INTO medical_referrals (need_id, to_facility, referral_date, created_by)
            VALUES (l_need, l_fid, l_date, l_admin) RETURNING referral_id INTO l_refid;
            UPDATE health_needs SET status = 'REFERRED' WHERE need_id = l_need;
            IF DBMS_RANDOM.VALUE < 0.6 THEN
              l_out := CASE rnd(0,3) WHEN 0 THEN 'TREATED' WHEN 1 THEN 'ADMITTED' WHEN 2 THEN 'TRANSFERRED' ELSE 'TREATED' END;
              l_part := rnd(1, 20);
              UPDATE medical_referrals SET status = 'CLOSED', closing_date = l_date + l_part, outcome = l_out WHERE referral_id = l_refid;
              UPDATE health_needs SET status = 'RESOLVED' WHERE need_id = l_need;
            END IF;
          END IF;
        END IF;
      END LOOP;
    END LOOP;

    -- Monthly humanitarian activities: each programme x each location x random category, 36 months
    FOR m IN 0 .. 35 LOOP
      FOR pr IN (SELECT programme_id, org_id FROM programmes WHERE status = 'APPROVED') LOOP
        l_locid := l_loc(rnd(1, l_loc.COUNT));
        l_date  := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -m) + rnd(0, 20);
        IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
        IF DBMS_RANDOM.VALUE < 0.5 THEN l_acat := l_soc(rnd(1, l_soc.COUNT)); ELSE l_acat := l_hlt(rnd(1, l_hlt.COUNT)); END IF;
        l_part := rnd(10, 400);
        l_period := TO_CHAR(l_date, 'YYYY-MM');
        INSERT INTO humanitarian_activities (org_id, programme_id, location_id, category_id, activity_date, period_code, participants, description, recorded_by)
        VALUES (pr.org_id, pr.programme_id, l_locid, l_acat, l_date, l_period, l_part, 'SYNTHETIC activity', l_admin);
      END LOOP;
    END LOOP;

    EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert ENABLE';
    pkg_assist.refresh_unmet_alerts;
    COMMIT;
    pkg_security.end_system_job;
  EXCEPTION WHEN OTHERS THEN
    BEGIN EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert ENABLE'; EXCEPTION WHEN OTHERS THEN NULL; END;
    pkg_security.end_system_job;
    ROLLBACK;
    RAISE;
  END;
END pkg_synth;
/
