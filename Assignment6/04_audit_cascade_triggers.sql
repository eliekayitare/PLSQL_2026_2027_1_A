-- ============================================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON ENROLLMENTS
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;

  INSERT INTO ENROLLMENT_AUDIT (
    audit_id, enrollment_id, student_id, course_id, action,
    old_status, new_status, old_score, new_score, old_grade, new_grade,
    changed_by, changed_at
  ) VALUES (
    ENROLLMENT_AUDIT_SEQ.NEXTVAL,
    NVL(:NEW.enrollment_id, :OLD.enrollment_id),
    NVL(:NEW.student_id,    :OLD.student_id),
    NVL(:NEW.course_id,     :OLD.course_id),
    v_action,
    :OLD.status, :NEW.status,
    :OLD.score,  :NEW.score,
    :OLD.grade,  :NEW.grade,
    USER, SYSTIMESTAMP
  );
END;
/

-- ============================================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON STUDENTS
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE ENROLLMENTS
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status = 'Active';
  DBMS_OUTPUT.PUT_LINE('Enrollments dropped: ' || SQL%ROWCOUNT);
END;
/

-- ============================================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON ENROLLMENTS
DECLARE
  v_code    COURSES.course_code%TYPE;
  v_max     COURSES.max_students%TYPE;
  v_active  NUMBER;
BEGIN
  BEGIN
    SELECT c.course_code, c.max_students, COUNT(e.enrollment_id)
    INTO   v_code, v_max, v_active
    FROM   COURSES c
    JOIN   ENROLLMENTS e ON e.course_id = c.course_id AND e.status = 'Active'
    GROUP BY c.course_code, c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
    AND    ROWNUM = 1;
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      v_code || ' has ' || v_active || ' of ' || v_max || ' seats taken');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END;
END;
/

-- ============================================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON ENROLLMENTS
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
  END IF;
END;
/