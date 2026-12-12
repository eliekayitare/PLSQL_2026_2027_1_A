SET SERVEROUTPUT ON SIZE UNLIMITED
-- ===========================================
-- TRIGGER: trg_enrollments_audit
-- Table: enrollments | Timing: AFTER | Level: ROW
-- Events: INSERT OR UPDATE OR DELETE | Rules: R7
-- Author: Mutangana Benoni | ID: 20252SEN412
-- Purpose: enforce R7 on enrollments
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW 
DECLARE v_action CHAR(1);
BEGIN
 IF INSERTING THEN v_action:='I'; ELSIF UPDATING THEN v_action:='U'; ELSE v_action:='D'; END IF;
 INSERT INTO enrollment_audit(audit_id,enrollment_id,student_id,course_id,action,old_status,new_status,old_score,new_score,old_grade,new_grade) VALUES(enrollment_audit_seq.NEXTVAL,NVL(:NEW.enrollment_id,:OLD.enrollment_id),NVL(:NEW.student_id,:OLD.student_id),NVL(:NEW.course_id,:OLD.course_id),v_action,:OLD.status,:NEW.status,:OLD.score,:NEW.score,:OLD.grade,:NEW.grade);
END;
/
SHOW ERRORS TRIGGER trg_enrollments_audit
-- ===========================================
-- TRIGGER: trg_students_status_cascade
-- Table: students | Timing: AFTER | Level: ROW
-- Events: UPDATE OF status | Rules: R8
-- Author: Mutangana Benoni | ID: 20252SEN412
-- Purpose: enforce R8 on students
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade AFTER UPDATE OF status ON students
FOR EACH ROW WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN UPDATE enrollments SET status='Dropped' WHERE student_id=:NEW.student_id AND status='Active'; DBMS_OUTPUT.PUT_LINE('Dropped: '||SQL%ROWCOUNT); END;
/
SHOW ERRORS TRIGGER trg_students_status_cascade
-- ===========================================
-- TRIGGER: trg_enrollments_capacity
-- Table: enrollments | Timing: AFTER | Level: STATEMENT
-- Events: INSERT OR UPDATE OF status | Rules: R4
-- Author: Mutangana Benoni | ID: 20252SEN412
-- Purpose: enforce R4 on enrollments
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity AFTER INSERT OR UPDATE OF status ON enrollments
 
BEGIN
 FOR r IN (SELECT c.course_code,c.max_students,COUNT(*) n FROM courses c JOIN enrollments e ON e.course_id=c.course_id WHERE e.status='Active' GROUP BY c.course_code,c.max_students HAVING COUNT(*)>c.max_students) LOOP
 trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,r.course_code||' has '||r.n||' of '||r.max_students||' seats taken');
 END LOOP;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity
-- ===========================================
-- TRIGGER: trg_enrollments_maintenance
-- Table: enrollments | Timing: BEFORE | Level: STATEMENT
-- Events: INSERT OR UPDATE OR DELETE | Rules: R10
-- Author: Mutangana Benoni | ID: 20252SEN412
-- Purpose: enforce R10 on enrollments
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance BEFORE INSERT OR UPDATE OR DELETE ON enrollments
 
BEGIN
 -- One check per statement, even when no rows match.
 IF trg_support_pkg.is_maintenance_mode THEN trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,NULL); END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance
