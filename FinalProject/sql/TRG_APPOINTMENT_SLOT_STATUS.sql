--------------------------------------------------------
--  DDL for Trigger TRG_APPOINTMENT_SLOT_STATUS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_APPOINTMENT_SLOT_STATUS" 
AFTER INSERT OR UPDATE OF status ON appointments
FOR EACH ROW
BEGIN
  IF :NEW.status IN ('BOOKED','COMPLETED','MISSED') THEN
    UPDATE availability_slots SET status = 'BOOKED' WHERE slot_id = :NEW.slot_id;
  ELSIF :NEW.status = 'CANCELLED' THEN
    UPDATE availability_slots SET status = 'OPEN' WHERE slot_id = :NEW.slot_id;
  END IF;
END trg_appointment_slot_status;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_APPOINTMENT_SLOT_STATUS" ENABLE
