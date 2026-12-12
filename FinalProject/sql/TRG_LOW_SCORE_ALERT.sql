--------------------------------------------------------
--  DDL for Trigger TRG_LOW_SCORE_ALERT
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_LOW_SCORE_ALERT" 
AFTER INSERT ON student_assessments
FOR EACH ROW
DECLARE
  v_enr   NUMBER;
  v_count NUMBER;
BEGIN
  IF :NEW.score IS NOT NULL AND :NEW.score < 40 THEN
    SELECT e.enrollment_id INTO v_enr
    FROM assessments a
    JOIN enrollments e ON e.module_code = a.module_code
                      AND e.presentation_code = a.presentation_code
                      AND e.student_id = :NEW.student_id
    WHERE a.assessment_id = :NEW.assessment_id;

    SELECT COUNT(*) INTO v_count FROM support_alerts
    WHERE enrollment_id = v_enr AND alert_type = 'LOW_SCORE' AND status = 'OPEN';

    IF v_count = 0 THEN
      INSERT INTO support_alerts (enrollment_id, alert_type, reason)
      VALUES (v_enr, 'LOW_SCORE',
              'Scored ' || :NEW.score || ' (below 40) on assessment ' || :NEW.assessment_id);
    END IF;
  END IF;
EXCEPTION WHEN NO_DATA_FOUND THEN
  NULL;  -- the student is not enrolled in this presentation: no alert
END trg_low_score_alert;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_LOW_SCORE_ALERT" ENABLE
