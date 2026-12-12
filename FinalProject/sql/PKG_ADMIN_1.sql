--------------------------------------------------------
--  DDL for Package Body PKG_ADMIN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_ADMIN" AS

  PROCEDURE get_staff(p_id NUMBER, p_role OUT VARCHAR2) IS
  BEGIN
    SELECT r.role_name INTO p_role
    FROM users u JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_id AND u.status = 'ACTIVE'
      AND r.role_name IN ('LECTURER','SUPPORT');
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20016,
      'User ' || NVL(TO_CHAR(p_id), 'NULL') || ' is not an active lecturer or support staff member.');
  END get_staff;

  PROCEDURE create_staff(p_actor NUMBER, p_username VARCHAR2, p_full_name VARCHAR2,
                         p_email VARCHAR2, p_role VARCHAR2, p_department VARCHAR2,
                         p_user_id OUT NUMBER) IS
  BEGIN
    pkg_security.require_role(p_actor, 'ADMIN');
    IF p_role IS NULL OR p_role NOT IN ('LECTURER','SUPPORT') THEN
      RAISE_APPLICATION_ERROR(-20010, 'Staff role must be LECTURER or SUPPORT.');
    END IF;
    IF p_username IS NULL OR p_full_name IS NULL OR p_department IS NULL THEN
      RAISE_APPLICATION_ERROR(-20011, 'Username, full name and department are required.');
    END IF;
    INSERT INTO users (username, full_name, email, role_id)
    VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), p_email,
            (SELECT role_id FROM roles WHERE role_name = p_role))
    RETURNING user_id INTO p_user_id;
    INSERT INTO staff_profiles (user_id, department) VALUES (p_user_id, p_department);
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Staff member created successfully! (User ID: ' || p_user_id || ')');
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20012, 'Username or email already exists.');
  END create_staff;

  PROCEDURE create_service(p_actor NUMBER, p_name VARCHAR2, p_category VARCHAR2,
                           p_minutes NUMBER, p_service_id OUT NUMBER) IS
  BEGIN
    pkg_security.require_role(p_actor, 'ADMIN');
    IF p_category IS NULL
       OR p_category NOT IN ('ACADEMIC','FEES','PORTAL','REGISTRATION','GENERAL') THEN
      RAISE_APPLICATION_ERROR(-20013,
        'Invalid category. Use ACADEMIC, FEES, PORTAL, REGISTRATION or GENERAL.');
    END IF;
    IF p_minutes IS NULL OR p_minutes NOT BETWEEN 5 AND 120 THEN
      RAISE_APPLICATION_ERROR(-20014, 'Duration must be between 5 and 120 minutes.');
    END IF;
    INSERT INTO support_services (service_name, category, duration_minutes)
    VALUES (TRIM(p_name), p_category, p_minutes)
    RETURNING service_id INTO p_service_id;
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Service created successfully! (Service ID: ' || p_service_id || ')');
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20015, 'A service with this name already exists.');
  END create_service;

  PROCEDURE assign_service(p_actor NUMBER, p_staff_id NUMBER, p_service_id NUMBER) IS
    v_role   VARCHAR2(20);
    v_active CHAR(1);
  BEGIN
    pkg_security.require_role(p_actor, 'ADMIN');
    get_staff(p_staff_id, v_role);
    BEGIN
      SELECT is_active INTO v_active FROM support_services WHERE service_id = p_service_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20017, 'Service ' || p_service_id || ' does not exist.');
    END;
    IF v_active = 'N' THEN
      RAISE_APPLICATION_ERROR(-20018, 'This service is not active.');
    END IF;
    INSERT INTO staff_services (staff_user_id, service_id, assigned_by)
    VALUES (p_staff_id, p_service_id, p_actor);
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Service ' || p_service_id || ' assigned to staff ' || p_staff_id || ' successfully.');
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20019, 'This service is already assigned to this staff member.');
  END assign_service;

  PROCEDURE assign_module(p_actor NUMBER, p_lecturer_id NUMBER,
                          p_module VARCHAR2, p_presentation VARCHAR2) IS
    v_role  VARCHAR2(20);
    v_count NUMBER;
  BEGIN
    pkg_security.require_role(p_actor, 'ADMIN');
    get_staff(p_lecturer_id, v_role);
    IF v_role <> 'LECTURER' THEN
      RAISE_APPLICATION_ERROR(-20020, 'Only lecturers can be assigned to modules.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM module_presentations
    WHERE module_code = p_module AND presentation_code = p_presentation;
    IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20021,
        'Module presentation ' || p_module || '/' || p_presentation || ' does not exist.');
    END IF;
    INSERT INTO module_assignments (lecturer_user_id, module_code, presentation_code, assigned_by)
    VALUES (p_lecturer_id, p_module, p_presentation, p_actor);
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Module ' || p_module || '/' || p_presentation || ' assigned to lecturer ' || p_lecturer_id || ' successfully.');
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20022,
      'This lecturer is already assigned to this module presentation.');
  END assign_module;

  PROCEDURE set_account_status(p_actor NUMBER, p_user_id NUMBER, p_status VARCHAR2) IS
  BEGIN
    pkg_security.require_role(p_actor, 'ADMIN');
    IF p_status IS NULL OR p_status NOT IN ('ACTIVE','INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20023, 'Status must be ACTIVE or INACTIVE.');
    END IF;
    IF p_user_id = p_actor AND p_status = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20024, 'An administrator cannot deactivate their own account.');
    END IF;
    UPDATE users SET status = p_status WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20025, 'User ' || p_user_id || ' does not exist.');
    END IF;
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ' status set to ' || p_status || ' successfully.');
  END set_account_status;

END pkg_admin;
