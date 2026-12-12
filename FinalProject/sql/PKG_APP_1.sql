--------------------------------------------------------
--  DDL for Package Body PKG_APP
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_APP" AS

  c_ts_fmt CONSTANT VARCHAR2(20) := 'DD-MON-YYYY HH24:MI';

  /* =================================================================
     Private helpers
     ================================================================= */

  -- Username -> user_id. Student usernames are upper case, staff lower case,
  -- so any case is accepted.
  FUNCTION get_uid(p_username VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT user_id INTO v_id
      FROM users
     WHERE username IN (TRIM(p_username), UPPER(TRIM(p_username)), LOWER(TRIM(p_username)));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Unknown username: ' || p_username);
  END get_uid;

  FUNCTION fmt(p_ts TIMESTAMP) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p_ts, c_ts_fmt);
  END fmt;

  FUNCTION parse_ts(p_text VARCHAR2) RETURN TIMESTAMP IS
  BEGIN
    RETURN TO_TIMESTAMP(TRIM(p_text), 'YYYY-MM-DD HH24:MI');
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(-20080,
        'Wrong date format "' || p_text || '". Use YYYY-MM-DD HH24:MI, for example 2026-12-10 10:00.');
  END parse_ts;

  -- One place that prints every error in the same clear way
  PROCEDURE report_error(p_code NUMBER, p_msg VARCHAR2) IS
  BEGIN
    IF p_code IN (-20001, -20002, -20003) THEN
      DBMS_OUTPUT.PUT_LINE('ACCESS DENIED: ' || p_msg);
    ELSIF p_code IN (-20080, -20081) THEN
      DBMS_OUTPUT.PUT_LINE('BAD INPUT: ' || p_msg);
    ELSIF p_code BETWEEN -20999 AND -20000 THEN
      DBMS_OUTPUT.PUT_LINE('RULE BROKEN: ' || p_msg);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || p_msg);
    END IF;
  END report_error;

  -- Shows one appointment after an action, so the trigger effect is visible
  PROCEDURE show_appointment(p_id NUMBER) IS
  BEGIN
    FOR r IN (SELECT a.appointment_id, a.status, sv.service_name,
                     st.full_name AS staff_name, s.slot_start,
                     s.status AS slot_status
                FROM appointments a
                JOIN availability_slots s ON s.slot_id = a.slot_id
                JOIN users st ON st.user_id = a.staff_user_id
                JOIN support_services sv ON sv.service_id = a.service_id
               WHERE a.appointment_id = p_id) LOOP
      DBMS_OUTPUT.PUT_LINE('  -> Appointment ' || r.appointment_id || ': ' || r.service_name
        || ' with ' || r.staff_name || ' at ' || fmt(r.slot_start)
        || ' | appointment ' || r.status || ' | slot ' || r.slot_status);
    END LOOP;
  END show_appointment;

  PROCEDURE appt_header IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 7) || RPAD('STUDENT', 20) || RPAD('STAFF', 18)
      || RPAD('SERVICE', 26) || RPAD('START', 19) || 'STATUS');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
  END appt_header;

  -- Lists appointments for a student (p_kind STUDENT, p_key = student_id),
  -- for a staff member (p_kind STAFF, p_key = user_id) or for everyone (ALL).
  -- Uses an explicit cursor with parameters.
  PROCEDURE list_appointments(p_kind VARCHAR2, p_key NUMBER, p_rows NUMBER) IS
    CURSOR c_appt(p_k VARCHAR2, p_id NUMBER) IS
      SELECT a.appointment_id, us.full_name AS student_name, st.full_name AS staff_name,
             sv.service_name, s.slot_start, a.status
        FROM appointments a
        JOIN availability_slots s ON s.slot_id = a.slot_id
        JOIN users us ON us.student_id = a.student_id
        JOIN users st ON st.user_id = a.staff_user_id
        JOIN support_services sv ON sv.service_id = a.service_id
       WHERE p_k = 'ALL'
          OR (p_k = 'STUDENT' AND a.student_id = p_id)
          OR (p_k = 'STAFF'   AND a.staff_user_id = p_id)
       ORDER BY s.slot_start DESC;
    v_n INTEGER := 0;
  BEGIN
    appt_header;
    FOR r IN c_appt(p_kind, p_key) LOOP
      EXIT WHEN v_n >= p_rows;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.appointment_id, 7)
        || RPAD(SUBSTR(r.student_name, 1, 19), 20)
        || RPAD(SUBSTR(r.staff_name, 1, 17), 18)
        || RPAD(SUBSTR(r.service_name, 1, 25), 26)
        || RPAD(fmt(r.slot_start), 19) || r.status);
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no appointments)');
    END IF;
  END list_appointments;

  /* =================================================================
     Any logged-in user
     ================================================================= */

  PROCEDURE list_services(p_username VARCHAR2) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_active(v_uid);
    DBMS_OUTPUT.PUT_LINE('--- Support services ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('SERVICE', 30) || RPAD('CATEGORY', 16)
      || RPAD('MINUTES', 9) || 'ACTIVE');
    FOR r IN (SELECT service_id, service_name, category, duration_minutes, is_active
                FROM support_services ORDER BY service_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.service_id, 5) || RPAD(r.service_name, 30)
        || RPAD(r.category, 16) || RPAD(r.duration_minutes, 9) || r.is_active);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END list_services;

  /* =================================================================
     Student
     ================================================================= */

  PROCEDURE student_open_slots(p_username VARCHAR2, p_service_id NUMBER) IS
    v_uid NUMBER;
    v_n   INTEGER := 0;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'STUDENT');
    DBMS_OUTPUT.PUT_LINE('--- Open slots for service ' || p_service_id || ' ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('SLOT', 8) || RPAD('STAFF', 22) || RPAD('ROLE', 11)
      || RPAD('START', 19) || 'END');
    FOR r IN (SELECT s.slot_id, u.full_name, rl.role_name, s.slot_start, s.slot_end
                FROM availability_slots s
                JOIN staff_services ss ON ss.staff_user_id = s.staff_user_id
                                      AND ss.service_id = p_service_id
                JOIN users u ON u.user_id = s.staff_user_id
                JOIN roles rl ON rl.role_id = u.role_id
               WHERE s.status = 'OPEN'
                 AND s.slot_start > SYSTIMESTAMP
               ORDER BY s.slot_start) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.slot_id, 8) || RPAD(r.full_name, 22)
        || RPAD(r.role_name, 11) || RPAD(fmt(r.slot_start), 19) || fmt(r.slot_end));
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no open slots for this service)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END student_open_slots;

  PROCEDURE student_book(p_username VARCHAR2, p_slot_id NUMBER,
                         p_service_id NUMBER, p_notes VARCHAR2 DEFAULT NULL) IS
    v_uid NUMBER;
    v_app NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_booking.book_appointment(v_uid, p_slot_id, p_service_id, p_notes, v_app);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: appointment ' || v_app || ' booked.');
    show_appointment(v_app);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END student_book;

  PROCEDURE student_my_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 10) IS
    v_uid NUMBER;
    v_sid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'STUDENT');
    SELECT student_id INTO v_sid FROM users WHERE user_id = v_uid;
    DBMS_OUTPUT.PUT_LINE('--- My appointments (latest ' || p_rows || ') ---');
    list_appointments('STUDENT', v_sid, p_rows);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END student_my_appointments;

  PROCEDURE student_my_alerts(p_username VARCHAR2) IS
    v_uid NUMBER;
    v_sid NUMBER;
    v_n   INTEGER := 0;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'STUDENT');
    SELECT student_id INTO v_sid FROM users WHERE user_id = v_uid;
    DBMS_OUTPUT.PUT_LINE('--- My support alerts ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 7) || RPAD('TYPE', 12) || RPAD('STATUS', 9)
      || RPAD('MODULE', 12) || 'REASON');
    FOR r IN (SELECT al.alert_id, al.alert_type, al.status, e.module_code,
                     e.presentation_code, al.reason
                FROM support_alerts al
                JOIN enrollments e ON e.enrollment_id = al.enrollment_id
               WHERE e.student_id = v_sid
               ORDER BY al.created_at DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.alert_id, 7) || RPAD(r.alert_type, 12)
        || RPAD(r.status, 9) || RPAD(r.module_code || '/' || r.presentation_code, 12)
        || SUBSTR(r.reason, 1, 60));
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no alerts)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END student_my_alerts;

  /* =================================================================
     Cancel (student own, staff own, admin any)
     ================================================================= */

  PROCEDURE cancel_appointment(p_username VARCHAR2, p_appointment_id NUMBER,
                               p_reason VARCHAR2) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_booking.cancel_appointment(v_uid, p_appointment_id, p_reason);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: appointment ' || p_appointment_id || ' cancelled.');
    show_appointment(p_appointment_id);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END cancel_appointment;

  /* =================================================================
     Lecturer and support staff
     ================================================================= */

  PROCEDURE staff_create_slot(p_username VARCHAR2, p_start VARCHAR2, p_end VARCHAR2) IS
    v_uid   NUMBER;
    v_start TIMESTAMP;
    v_end   TIMESTAMP;
    v_slot  NUMBER;
  BEGIN
    v_uid   := get_uid(p_username);
    v_start := parse_ts(p_start);
    v_end   := parse_ts(p_end);
    pkg_booking.create_slot(v_uid, v_start, v_end, v_slot);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: slot ' || v_slot || ' created, '
      || fmt(v_start) || ' to ' || fmt(v_end) || ' (OPEN).');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END staff_create_slot;

  PROCEDURE staff_my_slots(p_username VARCHAR2, p_rows NUMBER DEFAULT 10) IS
    v_uid NUMBER;
    v_n   INTEGER := 0;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'LECTURER,SUPPORT');
    DBMS_OUTPUT.PUT_LINE('--- My slots (latest ' || p_rows || ') ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('SLOT', 8) || RPAD('START', 19) || RPAD('END', 19) || 'STATUS');
    FOR r IN (SELECT slot_id, slot_start, slot_end, status
                FROM availability_slots
               WHERE staff_user_id = v_uid
               ORDER BY slot_start DESC
               FETCH FIRST p_rows ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.slot_id, 8) || RPAD(fmt(r.slot_start), 19)
        || RPAD(fmt(r.slot_end), 19) || r.status);
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no slots)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END staff_my_slots;

  PROCEDURE staff_my_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 10) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'LECTURER,SUPPORT');
    DBMS_OUTPUT.PUT_LINE('--- My appointments (latest ' || p_rows || ') ---');
    list_appointments('STAFF', v_uid, p_rows);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END staff_my_appointments;

  PROCEDURE staff_mark(p_username VARCHAR2, p_appointment_id NUMBER, p_status VARCHAR2) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_booking.mark_appointment(v_uid, p_appointment_id, UPPER(TRIM(p_status)));
    DBMS_OUTPUT.PUT_LINE('SUCCESS: appointment ' || p_appointment_id
      || ' marked ' || UPPER(TRIM(p_status)) || '.');
    show_appointment(p_appointment_id);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END staff_mark;

  /* =================================================================
     Lecturer
     ================================================================= */

  PROCEDURE lecturer_my_modules(p_username VARCHAR2) IS
    v_uid NUMBER;
    v_n   INTEGER := 0;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'LECTURER');
    DBMS_OUTPUT.PUT_LINE('--- My module presentations ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('MODULE', 10) || RPAD('PRESENTATION', 14) || 'ASSIGNED');
    FOR r IN (SELECT module_code, presentation_code, assigned_at
                FROM module_assignments
               WHERE lecturer_user_id = v_uid
               ORDER BY module_code, presentation_code) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.module_code, 10) || RPAD(r.presentation_code, 14)
        || fmt(r.assigned_at));
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no modules assigned)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END lecturer_my_modules;

  /* =================================================================
     Admin
     ================================================================= */

  PROCEDURE admin_list_users(p_username VARCHAR2) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'ADMIN');
    DBMS_OUTPUT.PUT_LINE('--- Staff and admin accounts ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 8) || RPAD('USERNAME', 14) || RPAD('NAME', 24)
      || RPAD('ROLE', 10) || 'STATUS');
    FOR r IN (SELECT u.user_id, u.username, u.full_name, rl.role_name, u.status
                FROM users u JOIN roles rl ON rl.role_id = u.role_id
               WHERE rl.role_name <> 'STUDENT'
               ORDER BY u.user_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.user_id, 8) || RPAD(r.username, 14)
        || RPAD(r.full_name, 24) || RPAD(r.role_name, 10) || r.status);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--- Student accounts by status ---');
    FOR r IN (SELECT u.status, COUNT(*) AS n
                FROM users u JOIN roles rl ON rl.role_id = u.role_id
               WHERE rl.role_name = 'STUDENT'
               GROUP BY u.status ORDER BY u.status) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.status, 10) || r.n);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_list_users;

  PROCEDURE admin_create_staff(p_username VARCHAR2, p_new_username VARCHAR2,
                               p_full_name VARCHAR2, p_email VARCHAR2,
                               p_role VARCHAR2, p_department VARCHAR2) IS
    v_uid NUMBER;
    v_new NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_admin.create_staff(v_uid, p_new_username, p_full_name, p_email,
                           UPPER(TRIM(p_role)), p_department, v_new);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: ' || UPPER(TRIM(p_role)) || ' account "'
      || p_new_username || '" created (user_id ' || v_new || ').');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_create_staff;

  PROCEDURE admin_create_service(p_username VARCHAR2, p_name VARCHAR2,
                                 p_category VARCHAR2, p_minutes NUMBER) IS
    v_uid NUMBER;
    v_sid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_admin.create_service(v_uid, p_name, UPPER(TRIM(p_category)), p_minutes, v_sid);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: service "' || p_name || '" created (service_id '
      || v_sid || ', ' || p_minutes || ' minutes).');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_create_service;

  PROCEDURE admin_assign_service(p_username VARCHAR2, p_staff_username VARCHAR2,
                                 p_service_id NUMBER) IS
    v_uid   NUMBER;
    v_staff NUMBER;
  BEGIN
    v_uid   := get_uid(p_username);
    v_staff := get_uid(p_staff_username);
    pkg_admin.assign_service(v_uid, v_staff, p_service_id);
    DBMS_OUTPUT.PUT_LINE('SUCCESS: service ' || p_service_id
      || ' assigned to ' || p_staff_username || '.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_assign_service;

  PROCEDURE admin_assign_module(p_username VARCHAR2, p_lecturer_username VARCHAR2,
                                p_module VARCHAR2, p_presentation VARCHAR2) IS
    v_uid  NUMBER;
    v_lect NUMBER;
  BEGIN
    v_uid  := get_uid(p_username);
    v_lect := get_uid(p_lecturer_username);
    pkg_admin.assign_module(v_uid, v_lect, UPPER(TRIM(p_module)), UPPER(TRIM(p_presentation)));
    DBMS_OUTPUT.PUT_LINE('SUCCESS: ' || p_lecturer_username || ' assigned to '
      || UPPER(TRIM(p_module)) || '/' || UPPER(TRIM(p_presentation)) || '.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_assign_module;

  PROCEDURE admin_set_status(p_username VARCHAR2, p_target_username VARCHAR2,
                             p_status VARCHAR2) IS
    v_uid    NUMBER;
    v_target NUMBER;
  BEGIN
    v_uid    := get_uid(p_username);
    v_target := get_uid(p_target_username);
    pkg_admin.set_account_status(v_uid, v_target, UPPER(TRIM(p_status)));
    DBMS_OUTPUT.PUT_LINE('SUCCESS: account ' || p_target_username
      || ' is now ' || UPPER(TRIM(p_status)) || '.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_set_status;

  PROCEDURE admin_all_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 15) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'ADMIN');
    DBMS_OUTPUT.PUT_LINE('--- All appointments (latest ' || p_rows || ') ---');
    list_appointments('ALL', NULL, p_rows);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_all_appointments;

  PROCEDURE admin_audit_log(p_username VARCHAR2, p_rows NUMBER DEFAULT 10) IS
    v_uid NUMBER;
    v_n   INTEGER := 0;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'ADMIN');
    DBMS_OUTPUT.PUT_LINE('--- Audit log (latest ' || p_rows || ') ---');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 7) || RPAD('WHEN', 16) || RPAD('TABLE', 20)
      || RPAD('ACTION', 8) || RPAD('BY', 24) || 'NEW VALUE');
    FOR r IN (SELECT audit_id, changed_at, table_name, action, changed_by, new_value
                FROM audit_log
               ORDER BY audit_id DESC
               FETCH FIRST p_rows ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.audit_id, 7)
        || RPAD(TO_CHAR(r.changed_at, 'DD-MON HH24:MI:SS'), 16)
        || RPAD(r.table_name, 20) || RPAD(r.action, 8)
        || RPAD(SUBSTR(NVL(r.changed_by, '-'), 1, 23), 24)
        || SUBSTR(NVL(r.new_value, '-'), 1, 40));
      v_n := v_n + 1;
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(audit log is empty)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END admin_audit_log;

  /* =================================================================
     Analytics: read-only, views only
     ================================================================= */

  PROCEDURE list_views(p_username VARCHAR2) IS
    v_uid NUMBER;
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'ADMIN,LECTURER,SUPPORT');
    DBMS_OUTPUT.PUT_LINE('--- Available views (use pkg_app.show_view) ---');
    FOR r IN (SELECT view_name FROM user_views ORDER BY view_name) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || r.view_name);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END list_views;

  -- Prints any view as a formatted table. The view name is checked against
  -- USER_VIEWS first, so nothing but an existing view can ever be queried.
  PROCEDURE show_view(p_username VARCHAR2, p_view VARCHAR2, p_rows NUMBER DEFAULT 15) IS
    c_w     CONSTANT INTEGER := 18;
    v_uid   NUMBER;
    v_name  user_views.view_name%TYPE;
    c       INTEGER;
    v_open  BOOLEAN := FALSE;
    v_n     INTEGER;
    v_cols  INTEGER;
    v_desc  DBMS_SQL.DESC_TAB2;
    v_val   VARCHAR2(4000);
    v_line  VARCHAR2(4000);
    v_count INTEGER := 0;
    v_code  NUMBER;
    v_msg   VARCHAR2(4000);
  BEGIN
    v_uid := get_uid(p_username);
    pkg_security.require_role(v_uid, 'ADMIN,LECTURER,SUPPORT');

    BEGIN
      SELECT view_name INTO v_name FROM user_views
       WHERE view_name = UPPER(TRIM(p_view));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20081, 'Unknown view "' || p_view
          || '". Run pkg_app.list_views to see the available views.');
    END;

    c := DBMS_SQL.OPEN_CURSOR;
    v_open := TRUE;
    DBMS_SQL.PARSE(c, 'SELECT * FROM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name), DBMS_SQL.NATIVE);
    DBMS_SQL.DESCRIBE_COLUMNS2(c, v_cols, v_desc);

    FOR i IN 1 .. v_cols LOOP
      DBMS_SQL.DEFINE_COLUMN(c, i, v_val, 4000);
      v_line := v_line || RPAD(SUBSTR(v_desc(i).col_name, 1, c_w - 1), c_w);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- ' || v_name || ' (first ' || p_rows || ' rows) ---');
    DBMS_OUTPUT.PUT_LINE(v_line);
    DBMS_OUTPUT.PUT_LINE(RPAD('-', LEAST(v_cols * c_w, 200), '-'));

    v_n := DBMS_SQL.EXECUTE(c);
    WHILE v_count < p_rows AND DBMS_SQL.FETCH_ROWS(c) > 0 LOOP
      v_line := NULL;
      FOR i IN 1 .. v_cols LOOP
        DBMS_SQL.COLUMN_VALUE(c, i, v_val);
        v_line := v_line || RPAD(SUBSTR(NVL(v_val, '-'), 1, c_w - 1), c_w);
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(v_line);
      v_count := v_count + 1;
    END LOOP;
    DBMS_SQL.CLOSE_CURSOR(c);

    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no rows)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      v_code := SQLCODE;
      v_msg  := SQLERRM;
      IF v_open AND DBMS_SQL.IS_OPEN(c) THEN
        DBMS_SQL.CLOSE_CURSOR(c);
      END IF;
      report_error(v_code, v_msg);
  END show_view;

END pkg_app;
