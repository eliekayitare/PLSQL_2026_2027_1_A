--------------------------------------------------------
--  DDL for Package Body PKG_REPORTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_REPORTS" AS
  PROCEDURE my_appointments(p_actor NUMBER, p_cur OUT SYS_REFCURSOR) IS
    v_role       VARCHAR2(50);
    v_student_id NUMBER;
  BEGIN
    pkg_security.require_active(p_actor);
    v_role := pkg_security.get_role(p_actor);
    SELECT student_id INTO v_student_id FROM users WHERE user_id = p_actor;

    OPEN p_cur FOR
      SELECT a.appointment_id,
             NVL(su.full_name, 'Student ' || a.student_id) AS student_name,
             a.staff_user_id,
             st.full_name  AS staff_name,
             sr.role_name  AS staff_role,
             sv.service_name,
             sl.slot_start,
             sl.slot_end,
             a.status, a.notes, a.cancel_reason, a.source
      FROM appointments a
      JOIN availability_slots sl ON sl.slot_id = a.slot_id
      JOIN users st              ON st.user_id = a.staff_user_id
      JOIN roles sr              ON sr.role_id = st.role_id
      JOIN support_services sv   ON sv.service_id = a.service_id
      LEFT JOIN users su         ON su.student_id = a.student_id
      WHERE v_role = 'ADMIN'
         OR (v_role = 'STUDENT' AND a.student_id = v_student_id)
         OR (v_role NOT IN ('ADMIN','STUDENT') AND a.staff_user_id = p_actor)
      ORDER BY sl.slot_start DESC;
  END my_appointments;
END pkg_reports;
