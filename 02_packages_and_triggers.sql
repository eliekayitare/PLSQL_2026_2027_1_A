-- 1. AUTH PACKAGE
CREATE OR REPLACE PACKAGE pkg_auth AS
    FUNCTION is_authorized(p_user_id IN NUMBER, p_required_role IN VARCHAR2) RETURN BOOLEAN;
    PROCEDURE check_access(p_user_id IN NUMBER, p_required_role IN VARCHAR2);
END pkg_auth;
/
CREATE OR REPLACE PACKAGE BODY pkg_auth AS
    FUNCTION is_authorized(p_user_id IN NUMBER, p_required_role IN VARCHAR2) RETURN BOOLEAN IS
        v_is_active CHAR(1);
        v_role_name VARCHAR2(30);
    BEGIN
        SELECT u.is_active, r.role_name INTO v_is_active, v_role_name FROM users u JOIN roles r ON u.role_id = r.role_id WHERE u.user_id = p_user_id;
        IF v_is_active = 'N' THEN RETURN FALSE; END IF;
        IF v_role_name != p_required_role AND v_role_name != 'Admin' THEN RETURN FALSE; END IF;
        RETURN TRUE;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN FALSE;
    END is_authorized;
    PROCEDURE check_access(p_user_id IN NUMBER, p_required_role IN VARCHAR2) IS
    BEGIN
        IF NOT is_authorized(p_user_id, p_required_role) THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: You do not have the required role or account is inactive.');
        END IF;
    END check_access;
END pkg_auth;
/

-- 2. SCHOOL MANAGEMENT PACKAGE
CREATE OR REPLACE PACKAGE pkg_school_management AS
    PROCEDURE register_student(p_user_id IN NUMBER, p_school_id IN NUMBER, p_first_name IN VARCHAR2, p_last_name IN VARCHAR2);
END pkg_school_management;
/
CREATE OR REPLACE PACKAGE BODY pkg_school_management AS
    PROCEDURE register_student(p_user_id IN NUMBER, p_school_id IN NUMBER, p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) IS
        v_capacity NUMBER;
        v_current_students NUMBER;
    BEGIN
        pkg_auth.check_access(p_user_id, 'Data Clerk');
        SELECT capacity INTO v_capacity FROM schools WHERE school_id = p_school_id;
        SELECT COUNT(*) INTO v_current_students FROM students WHERE school_id = p_school_id AND status = 'Active';
        IF v_current_students >= v_capacity THEN
            RAISE_APPLICATION_ERROR(-20004, 'Rule Violation: School is at maximum capacity.');
        END IF;
        INSERT INTO students (school_id, first_name, last_name, gender, status) VALUES (p_school_id, p_first_name, p_last_name, 'M', 'Active');
    END register_student;
END pkg_school_management;
/

-- 3. VIEWS
CREATE OR REPLACE VIEW v_attendance_trends AS
SELECT sch.school_name, COUNT(a.attendance_id) AS total_records, SUM(CASE WHEN a.status = 'Present' THEN 1 ELSE 0 END) AS present_count
FROM attendance a JOIN enrolments e ON a.enrolment_id = e.enrolment_id JOIN classes c ON e.class_id = c.class_id JOIN schools sch ON c.school_id = sch.school_id
GROUP BY sch.school_name;

CREATE OR REPLACE VIEW v_subject_performance AS
SELECT sub.subject_name, AVG(ass.score) AS avg_score, COUNT(ass.assessment_id) AS total_tests
FROM assessments ass JOIN subjects sub ON ass.subject_id = sub.subject_id
GROUP BY sub.subject_name;

CREATE OR REPLACE VIEW v_dropout_risk_overview AS
SELECT s.first_name || ' ' || s.last_name AS student_name, sch.school_name, a.reason, a.alert_status
FROM dropout_risk_alerts a JOIN students s ON a.student_id = s.student_id JOIN schools sch ON s.school_id = sch.school_id;

-- 4. TRIGGERS
CREATE OR REPLACE TRIGGER trg_calculate_grade
BEFORE INSERT OR UPDATE OF score ON assessments
FOR EACH ROW
BEGIN
    IF :NEW.score IS NULL THEN :NEW.grade := NULL;
    ELSIF :NEW.score >= 90 THEN :NEW.grade := 'A';
    ELSIF :NEW.score >= 80 THEN :NEW.grade := 'B';
    ELSIF :NEW.score >= 70 THEN :NEW.grade := 'C';
    ELSIF :NEW.score >= 60 THEN :NEW.grade := 'D';
    ELSE :NEW.grade := 'F'; END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_student_status
AFTER UPDATE OF status ON students
FOR EACH ROW
BEGIN
    IF :OLD.status != :NEW.status THEN
        INSERT INTO audit_log (table_name, action_type, changed_by, details) VALUES ('STUDENTS', 'UPDATE', USER, 'Student ID ' || :NEW.student_id || ' changed from ' || :OLD.status || ' to ' || :NEW.status);
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_create_dropout_alert
FOR INSERT ON attendance
COMPOUND TRIGGER
    TYPE t_enrolment_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    v_enrolment_ids t_enrolment_ids;
    v_counter PLS_INTEGER := 0;
    AFTER EACH ROW IS
    BEGIN
        IF :NEW.status = 'Absent' THEN
            v_counter := v_counter + 1;
            v_enrolment_ids(v_counter) := :NEW.enrolment_id;
        END IF;
    END AFTER EACH ROW;
    AFTER STATEMENT IS
        v_attendance_rate NUMBER;
        v_student_id NUMBER;
        v_term_id NUMBER;
        v_threshold NUMBER;
    BEGIN
        SELECT setting_value INTO v_threshold FROM system_settings WHERE setting_name = 'DROPOUT_THRESHOLD';
        FOR i IN 1 .. v_counter LOOP
            SELECT student_id, term_id INTO v_student_id, v_term_id FROM enrolments WHERE enrolment_id = v_enrolment_ids(i);
            SELECT (COUNT(CASE WHEN status = 'Present' THEN 1 END) / COUNT(*)) * 100 INTO v_attendance_rate FROM attendance WHERE enrolment_id = v_enrolment_ids(i);
            IF v_attendance_rate < v_threshold THEN
                INSERT INTO dropout_risk_alerts (student_id, term_id, reason, alert_status)
                SELECT v_student_id, v_term_id, 'Attendance dropped below threshold', 'Open' FROM dual
                WHERE NOT EXISTS (SELECT 1 FROM dropout_risk_alerts WHERE student_id = v_student_id AND alert_status = 'Open');
            END IF;
        END LOOP;
    END AFTER STATEMENT;
END trg_create_dropout_alert;
/

CREATE OR REPLACE TRIGGER trg_close_alerts_on_school_deactivate
AFTER UPDATE OF status ON schools
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status = 'Inactive')
BEGIN
    UPDATE dropout_risk_alerts SET alert_status = 'Resolved', reason = reason || ' (School Deactivated)'
    WHERE alert_status = 'Open' AND student_id IN (SELECT student_id FROM students WHERE school_id = :NEW.school_id);
END;
/