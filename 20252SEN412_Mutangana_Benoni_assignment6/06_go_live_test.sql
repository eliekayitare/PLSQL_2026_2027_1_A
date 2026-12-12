SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
 v_id NUMBER; v_student NUMBER; n NUMBER; v_score NUMBER; v_grade VARCHAR2(10); v_status VARCHAR2(30); v_date DATE; v_first VARCHAR2(100); v_last VARCHAR2(100); v_email VARCHAR2(200); v_since TIMESTAMP:=SYSTIMESTAMP;
 PROCEDURE check_result(label VARCHAR2,ok BOOLEAN) IS BEGIN DBMS_OUTPUT.PUT_LINE(label||CASE WHEN ok THEN ' PASS' ELSE ' FAIL' END); END;
BEGIN
 SELECT student_seq.NEXTVAL INTO v_student FROM dual;
 BEGIN
 UPDATE enrollments SET score=score WHERE score IS NOT NULL; n:=SQL%ROWCOUNT; SELECT COUNT(*) INTO v_score FROM enrollments WHERE score IS NOT NULL AND NVL(grade,'?')<>reg_util_pkg.letter_grade(score);
 DBMS_OUTPUT.PUT_LINE('Updated='||n||' mismatches='||v_score); check_result('G1',n=71 AND v_score=0);
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1 FAIL '||SQLERRM); END;
 BEGIN
 INSERT INTO students(student_id,first_name,last_name,email) VALUES(v_student,' jane ',' DOE','Jane.Doe@Email.com'); SELECT first_name,last_name,email,status INTO v_first,v_last,v_email,v_status FROM students WHERE student_id=v_student;
 check_result('G2',v_first='Jane' AND v_last='Doe' AND v_email='jane.doe@email.com' AND v_status='Active');
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2 FAIL '||SQLERRM); END;
 BEGIN
 INSERT INTO students(student_id,first_name,last_name,email) VALUES(student_seq.NEXTVAL,'Jane','Doe','jane.doe-at-email');
 check_result('G3',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G3',SQLCODE=trg_support_pkg.c_err_invalid_student); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE students SET status='Expelled' WHERE student_id=(SELECT student_id FROM students WHERE email='alice.j@email.com');
 check_result('G4',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G4',SQLCODE=trg_support_pkg.c_err_invalid_student); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 INSERT INTO enrollments(enrollment_id,student_id,course_id) VALUES(enrollment_seq.NEXTVAL,(SELECT student_id FROM students WHERE email='jack.a@email.com'),(SELECT course_id FROM courses WHERE course_code='CS202')); SELECT enrollment_id,enrollment_date,status INTO v_id,v_date,v_status FROM enrollments WHERE student_id=(SELECT student_id FROM students WHERE email='jack.a@email.com') AND course_id=(SELECT course_id FROM courses WHERE course_code='CS202');
 check_result('G5',TRUNC(v_date)=TRUNC(SYSDATE) AND v_status='Active');
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5 FAIL '||SQLERRM); END;
 BEGIN
 INSERT INTO enrollments(enrollment_id,student_id,course_id) VALUES(enrollment_seq.NEXTVAL,(SELECT student_id FROM students WHERE email='paul.t@email.com'),(SELECT course_id FROM courses WHERE course_code='CS501'));
 check_result('G6',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G6',SQLCODE=trg_support_pkg.c_err_gpa_too_low); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE students SET status='Suspended' WHERE student_id=(SELECT student_id FROM students WHERE email='willow.s@email.com'); SELECT COUNT(*) INTO n FROM enrollments WHERE student_id=(SELECT student_id FROM students WHERE email='willow.s@email.com') AND status='Dropped';
 check_result('G7',n=1);
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7 FAIL '||SQLERRM); END;
 BEGIN
 INSERT INTO enrollments(enrollment_id,student_id,course_id) VALUES(enrollment_seq.NEXTVAL,(SELECT student_id FROM students WHERE email='willow.s@email.com'),(SELECT course_id FROM courses WHERE course_code='CS302'));
 check_result('G8',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G8',SQLCODE=trg_support_pkg.c_err_student_not_active); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE courses SET max_students=3 WHERE course_id=(SELECT course_id FROM courses WHERE course_code='ENG101'); n:=SQL%ROWCOUNT;
 check_result('G9',n=1);
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9 FAIL '||SQLERRM); END;
 BEGIN
 INSERT INTO enrollments(enrollment_id,student_id,course_id) VALUES(enrollment_seq.NEXTVAL,(SELECT student_id FROM students WHERE email='tom.c@email.com'),(SELECT course_id FROM courses WHERE course_code='ENG101'));
 check_result('G10',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G10',SQLCODE=trg_support_pkg.c_err_course_full); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE courses SET max_students=2 WHERE course_id=(SELECT course_id FROM courses WHERE course_code='ENG101');
 check_result('G11',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G11',SQLCODE=trg_support_pkg.c_err_capacity_too_low); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE enrollments SET score=87.3 WHERE enrollment_id=v_id; SELECT score,grade INTO v_score,v_grade FROM enrollments WHERE enrollment_id=v_id;
 DBMS_OUTPUT.PUT_LINE('Score='||v_score||' grade='||v_grade); check_result('G12',v_score=87.5 AND v_grade='B');
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 FAIL '||SQLERRM); END;
 BEGIN
 UPDATE enrollments SET score=105 WHERE enrollment_id=5;
 check_result('G13',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G13',SQLCODE=trg_support_pkg.c_err_invalid_score); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 UPDATE enrollments SET grade='A' WHERE enrollment_id=5;
 check_result('G14',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G14',SQLCODE=trg_support_pkg.c_err_grade_change); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 BEGIN
 DELETE FROM courses WHERE course_code='CS101';
 check_result('G15',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G15',SQLCODE=trg_support_pkg.c_err_course_in_use); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 trg_support_pkg.set_maintenance_mode(TRUE);
 BEGIN
 DELETE FROM enrollments WHERE enrollment_id=75;
 check_result('G16',FALSE);
 EXCEPTION WHEN OTHERS THEN check_result('G16',SQLCODE=trg_support_pkg.c_err_maintenance_mode); DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
 trg_support_pkg.set_maintenance_mode(FALSE);
 BEGIN
 SELECT COUNT(CASE WHEN action='I' THEN 1 END),COUNT(CASE WHEN action='U' THEN 1 END),COUNT(CASE WHEN action='D' THEN 1 END) INTO n,v_score,v_student FROM enrollment_audit WHERE changed_at>=v_since;
 DBMS_OUTPUT.PUT_LINE('I='||n||' U='||v_score||' D='||v_student); check_result('G17',n=1 AND v_score=73 AND v_student=0);
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G17 FAIL '||SQLERRM); END;
 report_pkg.audit_report(v_since);
 ROLLBACK;
 BEGIN
 SELECT COUNT(*) INTO n FROM enrollments; SELECT COUNT(*) INTO v_student FROM students; SELECT max_students INTO v_score FROM courses WHERE course_id=(SELECT course_id FROM courses WHERE course_code='ENG101'); SELECT COUNT(*) INTO v_id FROM enrollment_audit;
 check_result('G18',n=75 AND v_student=50 AND v_score=35 AND v_id=0);
 EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G18 FAIL '||SQLERRM); END;
EXCEPTION WHEN OTHERS THEN trg_support_pkg.set_maintenance_mode(FALSE); ROLLBACK; RAISE;
END;
/
SELECT COUNT(*) enrollment_count FROM enrollments;
SELECT COUNT(*) student_count FROM students;
SELECT max_students FROM courses WHERE course_id=(SELECT course_id FROM courses WHERE course_code='ENG101');
SELECT COUNT(*) audit_count FROM enrollment_audit;
