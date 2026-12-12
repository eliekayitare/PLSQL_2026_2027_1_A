--------------------------------------------------------
--  DDL for Procedure CREATE_STUDENT_ACCOUNTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."CREATE_STUDENT_ACCOUNTS" AS
  v_created NUMBER;
  v_inactive NUMBER;
BEGIN
  INSERT INTO users (username, full_name, role_id, student_id, status)
  SELECT 'S' || s.student_id,
         'Student ' || s.student_id,
         1,
         s.student_id,
         CASE WHEN EXISTS (SELECT 1 FROM enrollments e
                           WHERE e.student_id = s.student_id
                             AND e.final_result <> 'Withdrawn')
              THEN 'ACTIVE' ELSE 'INACTIVE' END
  FROM students s
  WHERE NOT EXISTS (SELECT 1 FROM users u WHERE u.student_id = s.student_id);
  v_created := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_inactive FROM users
  WHERE role_id = 1 AND status = 'INACTIVE';

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('STUDENT ACCOUNTS: created=' || v_created
                       || ' | inactive (withdrew everywhere)=' || v_inactive);
END create_student_accounts;
