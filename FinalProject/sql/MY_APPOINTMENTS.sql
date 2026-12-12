--------------------------------------------------------
--  DDL for Procedure MY_APPOINTMENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."MY_APPOINTMENTS" (p_actor NUMBER, p_result OUT SYS_REFCURSOR) AS
  v_role    VARCHAR2(20);
  v_student NUMBER;
BEGIN
  pkg_security.require_role(p_actor, 'STUDENT,LECTURER,SUPPORT,ADMIN');
  v_role := pkg_security.get_role(p_actor);
  SELECT student_id INTO v_student FROM users WHERE user_id = p_actor;

  OPEN p_result FOR
    SELECT a.appointment_id, s.slot_start, s.slot_end, sv.service_name,
           st.full_name AS staff_name, a.status, a.notes, a.cancel_reason
    FROM appointments a
    JOIN availability_slots s  ON s.slot_id = a.slot_id
    JOIN support_services sv   ON sv.service_id = a.service_id
    JOIN users st              ON st.user_id = a.staff_user_id
    WHERE (v_role = 'ADMIN')
       OR (v_role = 'STUDENT' AND a.student_id = v_student)
       OR (v_role IN ('LECTURER','SUPPORT') AND a.staff_user_id = p_actor)
    ORDER BY s.slot_start DESC;
END my_appointments;
