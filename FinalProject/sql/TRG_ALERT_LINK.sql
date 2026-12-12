--------------------------------------------------------
--  DDL for Trigger TRG_ALERT_LINK
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_ALERT_LINK" 
AFTER INSERT OR UPDATE OF status ON appointments
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    UPDATE support_alerts
    SET status = 'BOOKED', appointment_id = :NEW.appointment_id
    WHERE status = 'OPEN'
      AND enrollment_id IN (SELECT enrollment_id FROM enrollments
                            WHERE student_id = :NEW.student_id);
  ELSIF UPDATING AND :NEW.status = 'CANCELLED' THEN
    UPDATE support_alerts
    SET status = 'OPEN', appointment_id = NULL
    WHERE appointment_id = :NEW.appointment_id AND status = 'BOOKED';
  END IF;
END trg_alert_link;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_ALERT_LINK" ENABLE
