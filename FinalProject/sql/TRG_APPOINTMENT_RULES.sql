--------------------------------------------------------
--  DDL for Trigger TRG_APPOINTMENT_RULES
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_APPOINTMENT_RULES" 
BEFORE INSERT ON appointments
FOR EACH ROW
DECLARE
  v_stu_status   VARCHAR2(10);
  v_staff_status VARCHAR2(10);
  v_slot_staff   NUMBER;
  v_slot_status  VARCHAR2(10);
BEGIN
  BEGIN
    SELECT status INTO v_stu_status FROM users WHERE student_id = :NEW.student_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20050, 'This student has no user account.');
  END;
  IF v_stu_status <> 'ACTIVE' THEN
    RAISE_APPLICATION_ERROR(-20051, 'An inactive student account cannot book appointments.');
  END IF;

  SELECT status INTO v_staff_status FROM users WHERE user_id = :NEW.staff_user_id;
  IF v_staff_status <> 'ACTIVE' THEN
    RAISE_APPLICATION_ERROR(-20052, 'Cannot book with an inactive staff member.');
  END IF;

  SELECT staff_user_id, status INTO v_slot_staff, v_slot_status
  FROM availability_slots WHERE slot_id = :NEW.slot_id;
  IF v_slot_staff <> :NEW.staff_user_id THEN
    RAISE_APPLICATION_ERROR(-20053, 'This slot does not belong to the selected staff member.');
  END IF;
  IF v_slot_status <> 'OPEN' THEN
    RAISE_APPLICATION_ERROR(-20036, 'This slot is not available (already booked or cancelled).');
  END IF;
END trg_appointment_rules;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_APPOINTMENT_RULES" ENABLE
