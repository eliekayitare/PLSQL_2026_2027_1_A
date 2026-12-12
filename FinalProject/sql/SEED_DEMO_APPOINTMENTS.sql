--------------------------------------------------------
--  DDL for Procedure SEED_DEMO_APPOINTMENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."SEED_DEMO_APPOINTMENTS" AS
  TYPE t_ids IS TABLE OF NUMBER;
  TYPE t_ts  IS TABLE OF TIMESTAMP;
  TYPE t_vc  IS TABLE OF VARCHAR2(300);
  TYPE t_map IS TABLE OF t_ids INDEX BY PLS_INTEGER;
  v_pool_all t_ids;
  v_pool_low t_ids;
  v_map      t_map;
  a_slot  t_ids; a_staff t_ids; a_start t_ts;
  o_stu t_ids := t_ids(); o_staff t_ids := t_ids(); o_svc t_ids := t_ids();
  o_slot t_ids := t_ids(); o_status t_vc := t_vc(); o_created t_ts := t_ts();
  o_canc t_ts := t_ts(); o_reason t_vc := t_vc();
  v_n NUMBER; v_slots NUMBER; v_r NUMBER; v_st VARCHAR2(10);
BEGIN
  SELECT COUNT(*) INTO v_n FROM appointments WHERE source = 'SEED';
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20070, 'Demo data has already been seeded.');
  END IF;

  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_appointments DISABLE';
  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_slots DISABLE';

  INSERT INTO availability_slots (staff_user_id, slot_start, slot_end, status)
  SELECT u.user_id, d.day + h.hr / 24, d.day + (h.hr + 1) / 24, 'OPEN'
  FROM users u
  CROSS JOIN (SELECT TRUNC(SYSDATE) - LEVEL AS day FROM dual CONNECT BY LEVEL <= 180) d
  CROSS JOIN (SELECT 9 AS hr FROM dual UNION ALL SELECT 10 FROM dual
              UNION ALL SELECT 11 FROM dual UNION ALL SELECT 14 FROM dual) h
  WHERE u.role_id IN (2, 3)
    AND d.day - TRUNC(d.day, 'IW') < 5;
  v_slots := SQL%ROWCOUNT;

  SELECT student_id BULK COLLECT INTO v_pool_all
  FROM users WHERE role_id = 1 AND status = 'ACTIVE';
  SELECT DISTINCT u.student_id BULK COLLECT INTO v_pool_low
  FROM student_assessments sa
  JOIN users u ON u.student_id = sa.student_id AND u.status = 'ACTIVE'
  WHERE sa.score < 40;

  FOR r IN (SELECT staff_user_id, service_id FROM staff_services ORDER BY 1, 2) LOOP
    IF NOT v_map.EXISTS(r.staff_user_id) THEN v_map(r.staff_user_id) := t_ids(); END IF;
    v_map(r.staff_user_id).EXTEND;
    v_map(r.staff_user_id)(v_map(r.staff_user_id).LAST) := r.service_id;
  END LOOP;

  SELECT slot_id, staff_user_id, slot_start BULK COLLECT INTO a_slot, a_staff, a_start
  FROM availability_slots WHERE slot_start < LOCALTIMESTAMP;

  FOR i IN 1 .. a_slot.COUNT LOOP
    IF DBMS_RANDOM.VALUE < 0.45 THEN
      o_stu.EXTEND; o_staff.EXTEND; o_svc.EXTEND; o_slot.EXTEND;
      o_status.EXTEND; o_created.EXTEND; o_canc.EXTEND; o_reason.EXTEND;
      v_n := o_stu.LAST;

      IF DBMS_RANDOM.VALUE < 0.6 AND v_pool_low.COUNT > 0 THEN
        o_stu(v_n) := v_pool_low(TRUNC(DBMS_RANDOM.VALUE(1, v_pool_low.COUNT + 1)));
      ELSE
        o_stu(v_n) := v_pool_all(TRUNC(DBMS_RANDOM.VALUE(1, v_pool_all.COUNT + 1)));
      END IF;
      o_staff(v_n) := a_staff(i);
      o_slot(v_n)  := a_slot(i);
      o_svc(v_n)   := v_map(a_staff(i))(TRUNC(DBMS_RANDOM.VALUE(1, v_map(a_staff(i)).COUNT + 1)));

      v_r := DBMS_RANDOM.VALUE;
      v_st := CASE WHEN v_r < 0.70 THEN 'COMPLETED' WHEN v_r < 0.88 THEN 'CANCELLED' ELSE 'MISSED' END;
      o_status(v_n)  := v_st;
      o_created(v_n) := a_start(i) - NUMTODSINTERVAL(DBMS_RANDOM.VALUE(1, 14), 'DAY');
      IF v_st = 'CANCELLED' THEN
        o_canc(v_n)   := a_start(i) - INTERVAL '1' DAY;
        o_reason(v_n) := 'Cancelled by student (demo data)';
      END IF;
    END IF;
  END LOOP;

  FORALL i IN 1 .. o_stu.COUNT
    INSERT INTO appointments (student_id, staff_user_id, service_id, slot_id, status,
                              source, created_at, cancelled_at, cancel_reason)
    VALUES (o_stu(i), o_staff(i), o_svc(i), o_slot(i), o_status(i),
            'SEED', o_created(i), o_canc(i), o_reason(i));

  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_appointments ENABLE';
  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_slots ENABLE';
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('SEED: slots=' || v_slots || ' appointments=' || o_stu.COUNT);
EXCEPTION WHEN OTHERS THEN
  ROLLBACK;
  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_appointments ENABLE';
  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_audit_slots ENABLE';
  RAISE;
END seed_demo_appointments;
