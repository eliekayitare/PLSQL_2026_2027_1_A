SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
 m VARCHAR2(400); eid NUMBER; oldscore NUMBER; newscore NUMBER; og NUMBER; ng NUMBER; n NUMBER; logs NUMBER; afterlogs NUMBER;
 PROCEDURE check_result(p VARCHAR2, ok BOOLEAN, actual VARCHAR2) IS BEGIN IF ok THEN DBMS_OUTPUT.PUT_LINE(p||' PASS: '||actual); ELSE DBMS_OUTPUT.PUT_LINE(p||' FAIL: '||actual); END IF; END;
BEGIN
 SELECT COUNT(*) INTO logs FROM registrar_log;
 registrar_pkg.reset_session;
 SAVEPOINT test_start;
 UPDATE students SET status='Suspended' WHERE student_id=1049;
 UPDATE courses SET max_students=3 WHERE course_id=115;
 registrar_pkg.enroll_student(1010,103,m); check_result('P1',m LIKE 'Enrolled:%',m);
 registrar_pkg.enroll_student(1001,'CS101',m); check_result('P2',m='Rejected: ALREADY ENROLLED',m);
 registrar_pkg.enroll_student(1016,'CS501',m); check_result('P3',m='Rejected: GPA TOO LOW',m);
 registrar_pkg.enroll_student(1049,104,m); check_result('P4',m='Rejected: STUDENT NOT ACTIVE',m);
 registrar_pkg.enroll_student(1020,'ENG101',m); check_result('P5',m='Rejected: COURSE FULL',m);
 registrar_pkg.enroll_student(1030,'XX999',m); check_result('P6',m='Rejected: COURSE NOT FOUND',m);
 check_result('P7',reg_util_pkg.seats_left(103)=14 AND reg_util_pkg.seats_left('CS202')=14,reg_util_pkg.seats_left(103)||' / '||reg_util_pkg.seats_left('CS202'));
 SELECT enrollment_id INTO eid FROM enrollments WHERE student_id=1010 AND course_id=103;
 registrar_pkg.record_score(eid,87.3,m); check_result('P8',m='Score saved: 87.5 (B)',m);
 SELECT score INTO oldscore FROM enrollments WHERE enrollment_id=5;
 registrar_pkg.record_score(5,105,m); SELECT score INTO newscore FROM enrollments WHERE enrollment_id=5;
 check_result('P9',m LIKE 'Rejected:%' AND oldscore=newscore,m||'; score='||newscore);
 registrar_pkg.recalculate_gpa(1010,og,ng); check_result('P10',og=2.8 AND ng=3.15,og||' -> '||ng||' (PDF says 3.05; formula gives 3.15)');
 check_result('P11',report_pkg.tuition_for_student(1001)=2100000 AND report_pkg.tuition_for_student(1010)=1500000,report_pkg.tuition_for_student(1001)||' / '||report_pkg.tuition_for_student(1010));
 DBMS_OUTPUT.PUT_LINE('P12: compare counters 1,5,1,1,1'); registrar_pkg.print_session_summary;
 ROLLBACK TO test_start;
 DBMS_OUTPUT.PUT_LINE('After rollback, before reset:'); registrar_pkg.print_session_summary;
 DBMS_OUTPUT.PUT_LINE('P13: compare all counters to zero'); registrar_pkg.reset_session; registrar_pkg.print_session_summary;
 BEGIN EXECUTE IMMEDIATE 'BEGIN DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010,103)); END;'; check_result('P14',FALSE,'Private routine accessible'); EXCEPTION WHEN OTHERS THEN check_result('P14',INSTR(SQLERRM,'PLS-00302')>0,SQLERRM); END;
 SELECT COUNT(*) INTO n FROM enrollments; SELECT COUNT(*) INTO afterlogs FROM registrar_log;
 check_result('P15',n=75 AND logs=afterlogs,'Enrollments='||n||'; new log rows='||(afterlogs-logs));
EXCEPTION WHEN OTHERS THEN ROLLBACK TO test_start; RAISE;
END;
/
SELECT COUNT(*) enrollment_count FROM enrollments;
