--------------------------------------------------------
--  DDL for Package Body PKG_BOOKING
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_BOOKING" AS

  PROCEDURE create_slot(p_actor NUMBER, p_start TIMESTAMP, p_end TIMESTAMP,
                        p_slot_id OUT NUMBER) IS
    v_minutes NUMBER;
    v_overlap NUMBER;
  BEGIN
    pkg_security.require_role(p_actor, 'LECTURER,SUPPORT');
    IF p_start IS NULL OR p_end IS NULL OR p_end <= p_start THEN
      RAISE_APPLICATION_ERROR(-20031,
        'Start and end times are required, and the end must be after the start.');
    END IF;
    IF p_start <= LOCALTIMESTAMP THEN
      RAISE_APPLICATION_ERROR(-20030, 'A slot must start in the future.');
    END IF;
    v_minutes := (CAST(p_end AS DATE) - CAST(p_start AS DATE)) * 24 * 60;
    IF v_minutes NOT BETWEEN 15 AND 180 THEN
      RAISE_APPLICATION_ERROR(-20032, 'A slot must last between 15 and 180 minutes.');
    END IF;
    SELECT COUNT(*) INTO v_overlap FROM availability_slots
    WHERE staff_user_id = p_actor AND status <> 'CANCELLED'
      AND slot_start < p_end AND slot_end > p_start;
    IF v_overlap > 0 THEN
      RAISE_APPLICATION_ERROR(-20033, 'You already have a slot that overlaps this time.');
    END IF;
    INSERT INTO availability_slots (staff_user_id, slot_start, slot_end)
    VALUES (p_actor, p_start, p_end)
    RETURNING slot_id INTO p_slot_id;
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Slot created successfully! (Slot ID: ' || p_slot_id || ')');
  END create_slot;

  PROCEDURE book_appointment(p_actor NUMBER, p_slot_id NUMBER, p_service_id NUMBER,
                             p_notes VARCHAR2, p_appointment_id OUT NUMBER) IS
    v_student NUMBER;
    v_staff   NUMBER;
    v_start   TIMESTAMP;
    v_end     TIMESTAMP;
    v_status  VARCHAR2(10);
    v_count   NUMBER;
  BEGIN
    pkg_security.require_role(p_actor, 'STUDENT');
    SELECT student_id INTO v_student FROM users WHERE user_id = p_actor;
    IF v_student IS NULL THEN
      RAISE_APPLICATION_ERROR(-20034, 'This account is not linked to a student record.');
    END IF;

    BEGIN
      SELECT staff_user_id, slot_start, slot_end, status
      INTO v_staff, v_start, v_end, v_status
      FROM availability_slots WHERE slot_id = p_slot_id FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20035, 'Slot ' || NVL(TO_CHAR(p_slot_id), 'NULL') || ' does not exist.');
    END;

    IF v_status <> 'OPEN' THEN
      RAISE_APPLICATION_ERROR(-20036, 'This slot is not available (already booked or cancelled).');
    END IF;
    IF v_start <= LOCALTIMESTAMP THEN
      RAISE_APPLICATION_ERROR(-20037, 'This slot has already started or passed.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM staff_services ss JOIN support_services sv ON sv.service_id = ss.service_id
    WHERE ss.staff_user_id = v_staff AND ss.service_id = p_service_id AND sv.is_active = 'Y';
    IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20038,
        'This staff member does not offer the selected service (or it is inactive).');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM appointments a JOIN availability_slots s ON s.slot_id = a.slot_id
    WHERE a.student_id = v_student AND a.status = 'BOOKED'
      AND s.slot_start < v_end AND s.slot_end > v_start;
    IF v_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20040, 'You already have an appointment that overlaps this time.');
    END IF;

    INSERT INTO appointments (student_id, staff_user_id, service_id, slot_id, notes)
    VALUES (v_student, v_staff, p_service_id, p_slot_id, p_notes)
    RETURNING appointment_id INTO p_appointment_id;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Your appointment has been booked successfully!');
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20036, 'This slot was just booked by someone else.');
  END book_appointment;

  PROCEDURE cancel_appointment(p_actor NUMBER, p_appointment_id NUMBER, p_reason VARCHAR2) IS
    v_role      VARCHAR2(20);
    v_my_stu    NUMBER;
    v_a_student NUMBER;
    v_a_staff   NUMBER;
    v_a_status  VARCHAR2(10);
    v_start     TIMESTAMP;
  BEGIN
    pkg_security.require_role(p_actor, 'STUDENT,LECTURER,SUPPORT,ADMIN');
    v_role := pkg_security.get_role(p_actor);
    BEGIN
      SELECT a.student_id, a.staff_user_id, a.status, s.slot_start
      INTO v_a_student, v_a_staff, v_a_status, v_start
      FROM appointments a JOIN availability_slots s ON s.slot_id = a.slot_id
      WHERE a.appointment_id = p_appointment_id
      FOR UPDATE OF a.status;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20041, 'Appointment ' || NVL(TO_CHAR(p_appointment_id), 'NULL') || ' does not exist.');
    END;

    IF v_role = 'STUDENT' THEN
      SELECT student_id INTO v_my_stu FROM users WHERE user_id = p_actor;
      IF v_my_stu IS NULL OR v_my_stu <> v_a_student THEN
        RAISE_APPLICATION_ERROR(-20042, 'You can only manage your own appointments.');
      END IF;
    ELSIF v_role IN ('LECTURER','SUPPORT') AND v_a_staff <> p_actor THEN
      RAISE_APPLICATION_ERROR(-20042, 'You can only manage appointments assigned to you.');
    END IF;

    IF v_a_status <> 'BOOKED' THEN
      RAISE_APPLICATION_ERROR(-20043, 'Only booked appointments can be cancelled.');
    END IF;
    IF v_start <= LOCALTIMESTAMP THEN
      RAISE_APPLICATION_ERROR(-20044, 'The session has already started and can no longer be cancelled.');
    END IF;

    UPDATE appointments
    SET status = 'CANCELLED', cancel_reason = p_reason, cancelled_at = SYSTIMESTAMP
    WHERE appointment_id = p_appointment_id;
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Appointment ' || p_appointment_id || ' cancelled successfully.');
  END cancel_appointment;

  PROCEDURE mark_appointment(p_actor NUMBER, p_appointment_id NUMBER, p_status VARCHAR2) IS
    v_role     VARCHAR2(20);
    v_a_staff  NUMBER;
    v_a_status VARCHAR2(10);
    v_start    TIMESTAMP;
  BEGIN
    pkg_security.require_role(p_actor, 'LECTURER,SUPPORT,ADMIN');
    v_role := pkg_security.get_role(p_actor);
    IF p_status IS NULL OR p_status NOT IN ('COMPLETED','MISSED') THEN
      RAISE_APPLICATION_ERROR(-20045, 'Status must be COMPLETED or MISSED.');
    END IF;
    BEGIN
      SELECT a.staff_user_id, a.status, s.slot_start
      INTO v_a_staff, v_a_status, v_start
      FROM appointments a JOIN availability_slots s ON s.slot_id = a.slot_id
      WHERE a.appointment_id = p_appointment_id
      FOR UPDATE OF a.status;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20041, 'Appointment ' || NVL(TO_CHAR(p_appointment_id), 'NULL') || ' does not exist.');
    END;
    IF v_role <> 'ADMIN' AND v_a_staff <> p_actor THEN
      RAISE_APPLICATION_ERROR(-20042, 'You can only manage appointments assigned to you.');
    END IF;
    IF v_a_status <> 'BOOKED' THEN
      RAISE_APPLICATION_ERROR(-20046, 'Only booked appointments can be marked completed or missed.');
    END IF;
    IF v_start > LOCALTIMESTAMP THEN
      RAISE_APPLICATION_ERROR(-20047, 'The session has not started yet.');
    END IF;
    UPDATE appointments SET status = p_status WHERE appointment_id = p_appointment_id;
    COMMIT;
        DBMS_OUTPUT.PUT_LINE('Appointment ' || p_appointment_id || ' marked as ' || p_status || ' successfully.');
  END mark_appointment;

END pkg_booking;
