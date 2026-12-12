--------------------------------------------------------
--  DDL for Procedure GENERATE_RISK_ALERTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."GENERATE_RISK_ALERTS" (p_actor NUMBER) AS
  v_low NUMBER; v_eng NUMBER;
BEGIN
  pkg_security.require_role(p_actor, 'ADMIN');

  INSERT INTO support_alerts (enrollment_id, alert_type, reason)
  SELECT e.enrollment_id, 'LOW_SCORE',
         'Lowest score ' || MIN(sa.score) || ' (below 40) in this presentation'
  FROM enrollments e
  JOIN users u ON u.student_id = e.student_id AND u.status = 'ACTIVE'
  JOIN assessments a ON a.module_code = e.module_code
                    AND a.presentation_code = e.presentation_code
  JOIN student_assessments sa ON sa.assessment_id = a.assessment_id
                             AND sa.student_id = e.student_id
  WHERE sa.score < 40
    AND NOT EXISTS (SELECT 1 FROM support_alerts x
                    WHERE x.enrollment_id = e.enrollment_id AND x.alert_type = 'LOW_SCORE')
  GROUP BY e.enrollment_id;
  v_low := SQL%ROWCOUNT;

  INSERT INTO support_alerts (enrollment_id, alert_type, reason)
  SELECT r.enrollment_id, 'LOW_ENGAGEMENT',
         'Fewer than 10 clicks in ' || r.low_weeks || ' of the first 8 weeks (' || r.risk_level || ' risk)'
  FROM v_student_risk r
  JOIN users u ON u.student_id = r.student_id AND u.status = 'ACTIVE'
  WHERE r.risk_level IN ('HIGH','CRITICAL')
    AND NOT EXISTS (SELECT 1 FROM support_alerts x
                    WHERE x.enrollment_id = r.enrollment_id AND x.alert_type = 'LOW_ENGAGEMENT');
  v_eng := SQL%ROWCOUNT;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('LOW_SCORE alerts: ' || v_low || ', LOW_ENGAGEMENT alerts: ' || v_eng);
END generate_risk_alerts;
