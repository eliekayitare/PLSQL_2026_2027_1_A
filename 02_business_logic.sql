-- ============================================================
-- IVACMS - 02_business_logic.sql
-- Package PKG_IVACMS (procedures, functions, exceptions, roles) + triggers
-- ALL business rules live here in PL/SQL.
-- Error codes: -20001 not logged in | -20002 user inactive | -20003 role not allowed
-- -20004 visit not approved | -20005 outside validity window | -20006 already inside
-- -20007 no open entry / exit already recorded | -20008 visitor has history, no delete
-- -20009 invalid approver | -20010 invalid guard | -20011 visitor/host not found
-- -20012 final status cannot change | -20013 duplicate visitor | -20014 visit not pending
-- -20015 wrong location/access point | -20016 exit before entry
-- ============================================================
CREATE OR REPLACE PACKAGE pkg_ivacms AS
  g_user_id NUMBER;                       -- logged-in user (session state)
  g_bulk    BOOLEAN := FALSE;             -- TRUE only during historical data load

  e_not_logged_in  EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_logged_in ,-20001);
  e_user_inactive  EXCEPTION; PRAGMA EXCEPTION_INIT(e_user_inactive ,-20002);
  e_role_denied    EXCEPTION; PRAGMA EXCEPTION_INIT(e_role_denied   ,-20003);
  e_not_approved   EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_approved  ,-20004);
  e_expired        EXCEPTION; PRAGMA EXCEPTION_INIT(e_expired       ,-20005);
  e_already_inside EXCEPTION; PRAGMA EXCEPTION_INIT(e_already_inside,-20006);
  e_no_open_entry  EXCEPTION; PRAGMA EXCEPTION_INIT(e_no_open_entry ,-20007);

  PROCEDURE login(p_username VARCHAR2);
  PROCEDURE logout;
  PROCEDURE assert_role(p_roles VARCHAR2);      -- e.g. 'ADMIN,RECEPTIONIST'
  PROCEDURE register_visitor(p_name VARCHAR2, p_national_id VARCHAR2, p_phone VARCHAR2,
                             p_email VARCHAR2, p_visitor_id OUT NUMBER);
  PROCEDURE request_visit(p_visitor_id NUMBER, p_host_id NUMBER, p_purpose VARCHAR2,
                          p_from DATE, p_until DATE, p_visit_id OUT NUMBER);
  PROCEDURE decide_visit(p_visit_id NUMBER, p_decision VARCHAR2, p_reason VARCHAR2 DEFAULT NULL);
  PROCEDURE record_entry(p_visit_id NUMBER, p_point_id NUMBER);
  PROCEDURE record_exit(p_visit_id NUMBER);
  PROCEDURE expire_old_visits;
  FUNCTION  is_authorized(p_visit_id NUMBER) RETURN VARCHAR2;
  FUNCTION  visit_status(p_visit_id NUMBER, p_national_id VARCHAR2) RETURN VARCHAR2;
  PROCEDURE log_denied(p_visit_id NUMBER, p_visitor_id NUMBER, p_guard_id NUMBER, p_reason VARCHAR2);
END pkg_ivacms;
/
CREATE OR REPLACE PACKAGE BODY pkg_ivacms AS
  e_fk EXCEPTION; PRAGMA EXCEPTION_INIT(e_fk,-2291);

  PROCEDURE login(p_username VARCHAR2) IS
    v_id app_users.user_id%TYPE; v_st app_users.status%TYPE;
  BEGIN
    SELECT user_id, status INTO v_id, v_st FROM app_users WHERE username = LOWER(p_username);
    IF v_st <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002,'Account '||p_username||' is inactive: no action allowed');
    END IF;
    g_user_id := v_id;
    DBMS_OUTPUT.PUT_LINE('Logged in as '||p_username);
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20001,'Unknown user '||p_username);
  END;

  PROCEDURE logout IS BEGIN g_user_id := NULL; END;

  PROCEDURE assert_role(p_roles VARCHAR2) IS
    v_role roles.role_name%TYPE; v_st app_users.status%TYPE;
  BEGIN
    IF g_user_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001,'You must log in first (pkg_ivacms.login)');
    END IF;
    SELECT r.role_name, u.status INTO v_role, v_st
      FROM app_users u JOIN roles r ON r.role_id = u.role_id WHERE u.user_id = g_user_id;
    IF v_st <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002,'Your account is inactive: no action allowed');
    END IF;
    IF INSTR(','||p_roles||',', ','||v_role||',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20003,'Role '||v_role||' is not allowed to do this action (needs: '||p_roles||')');
    END IF;
  END;

  PROCEDURE register_visitor(p_name VARCHAR2, p_national_id VARCHAR2, p_phone VARCHAR2,
                             p_email VARCHAR2, p_visitor_id OUT NUMBER) IS
  BEGIN
    assert_role('ADMIN,RECEPTIONIST');
    IF NOT REGEXP_LIKE(p_national_id,'^[0-9]{16}$') THEN
      RAISE_APPLICATION_ERROR(-20017,'National ID must be exactly 16 digits');
    END IF;
    p_visitor_id := seq_visitor.NEXTVAL;
    INSERT INTO visitors(visitor_id,full_name,national_id,phone,email)
    VALUES (p_visitor_id, INITCAP(TRIM(p_name)), p_national_id, p_phone, p_email);
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    RAISE_APPLICATION_ERROR(-20013,'A visitor with national ID '||p_national_id||' already exists');
  END;

  PROCEDURE request_visit(p_visitor_id NUMBER, p_host_id NUMBER, p_purpose VARCHAR2,
                          p_from DATE, p_until DATE, p_visit_id OUT NUMBER) IS
    v_loc hosts.location_id%TYPE;
  BEGIN
    assert_role('ADMIN,RECEPTIONIST');
    SELECT location_id INTO v_loc FROM hosts WHERE host_id = p_host_id AND status='ACTIVE';
    p_visit_id := seq_visit.NEXTVAL;
    INSERT INTO visits(visit_id,visitor_id,host_id,location_id,purpose,visit_date,valid_from,valid_until,requested_by)
    VALUES (p_visit_id,p_visitor_id,p_host_id,v_loc,p_purpose,TRUNC(p_from),p_from,p_until,g_user_id);
  EXCEPTION
    WHEN NO_DATA_FOUND OR e_fk THEN
      RAISE_APPLICATION_ERROR(-20011,'Visitor or active host not found');
  END;

  PROCEDURE decide_visit(p_visit_id NUMBER, p_decision VARCHAR2, p_reason VARCHAR2 DEFAULT NULL) IS
    v_new VARCHAR2(10);
  BEGIN
    assert_role('APPROVER');
    v_new := CASE UPPER(p_decision) WHEN 'APPROVE' THEN 'APPROVED' WHEN 'REJECT' THEN 'REJECTED' END;
    IF v_new IS NULL THEN RAISE_APPLICATION_ERROR(-20018,'Decision must be APPROVE or REJECT'); END IF;
    IF v_new='REJECTED' AND p_reason IS NULL THEN
      RAISE_APPLICATION_ERROR(-20019,'A rejection reason is required');
    END IF;
    UPDATE visits SET status=v_new, decided_by=g_user_id, reject_reason=p_reason
     WHERE visit_id=p_visit_id AND status='PENDING';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20014,'Visit '||p_visit_id||' not found or not PENDING');
    END IF;
  END;

  PROCEDURE record_entry(p_visit_id NUMBER, p_point_id NUMBER) IS
  BEGIN
    assert_role('GUARD');
    INSERT INTO access_logs(log_id,visit_id,visitor_id,point_id,guard_id,entry_time)
    VALUES (seq_log.NEXTVAL,p_visit_id,0,p_point_id,g_user_id,SYSDATE);   -- trigger sets real visitor_id
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    log_denied(p_visit_id,NULL,g_user_id,'Visitor already inside');
    RAISE_APPLICATION_ERROR(-20006,'Visitor is already inside the facility: entry refused');
  END;

  PROCEDURE record_exit(p_visit_id NUMBER) IS
  BEGIN
    assert_role('GUARD');
    UPDATE access_logs SET exit_time=SYSDATE, exit_guard_id=g_user_id
     WHERE visit_id=p_visit_id AND exit_time IS NULL;
    IF SQL%ROWCOUNT = 0 THEN
      log_denied(p_visit_id,NULL,g_user_id,'Exit without open entry');
      RAISE_APPLICATION_ERROR(-20007,'No open entry for visit '||p_visit_id||': exit refused');
    END IF;
  END;

  PROCEDURE expire_old_visits IS      -- Rule 4, BULK COLLECT + FORALL
    TYPE t_ids IS TABLE OF visits.visit_id%TYPE;
    v_ids t_ids;
  BEGIN
    SELECT visit_id BULK COLLECT INTO v_ids FROM visits
     WHERE status IN ('PENDING','APPROVED') AND valid_until < SYSDATE;
    FORALL i IN 1..v_ids.COUNT UPDATE visits SET status='EXPIRED' WHERE visit_id=v_ids(i);
    DBMS_OUTPUT.PUT_LINE(v_ids.COUNT||' visit(s) expired');
  END;

  FUNCTION is_authorized(p_visit_id NUMBER) RETURN VARCHAR2 IS
    v_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM visits
     WHERE visit_id=p_visit_id AND status='APPROVED' AND SYSDATE BETWEEN valid_from AND valid_until;
    RETURN CASE WHEN v_n=1 THEN 'Y' ELSE 'N' END;
  END;

  FUNCTION visit_status(p_visit_id NUMBER, p_national_id VARCHAR2) RETURN VARCHAR2 IS  -- VISITOR role use
    v_st visits.status%TYPE;
  BEGIN
    SELECT v.status INTO v_st FROM visits v JOIN visitors x ON x.visitor_id=v.visitor_id
     WHERE v.visit_id=p_visit_id AND x.national_id=p_national_id;
    RETURN v_st;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'NOT FOUND';
  END;

  PROCEDURE log_denied(p_visit_id NUMBER, p_visitor_id NUMBER, p_guard_id NUMBER, p_reason VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;     -- survives the rollback of the refused statement
  BEGIN
    INSERT INTO denied_attempts(attempt_id,visit_id,visitor_id,guard_id,reason)
    VALUES (seq_denied.NEXTVAL,p_visit_id,p_visitor_id,p_guard_id,p_reason);
    COMMIT;
  END;
END pkg_ivacms;
/

-- ================= TRIGGERS =================
-- T1: rules on visits (requester/approver checks, final status protection)
CREATE OR REPLACE TRIGGER trg_visits_biu BEFORE INSERT OR UPDATE ON visits FOR EACH ROW
DECLARE v_cnt NUMBER;
BEGIN
  IF pkg_ivacms.g_bulk THEN RETURN; END IF;
  IF INSERTING THEN
    :NEW.status := 'PENDING'; :NEW.created_at := SYSDATE;
  ELSE
    IF :OLD.status IN ('REJECTED','EXPIRED','COMPLETED') AND :NEW.status <> :OLD.status THEN
      RAISE_APPLICATION_ERROR(-20012,'Visit is '||:OLD.status||': its status can no longer change');
    END IF;
    IF :OLD.status='PENDING' AND :NEW.status IN ('APPROVED','REJECTED') THEN
      SELECT COUNT(*) INTO v_cnt FROM app_users u JOIN roles r ON r.role_id=u.role_id
       WHERE u.user_id=:NEW.decided_by AND u.status='ACTIVE' AND r.role_name='APPROVER';
      IF v_cnt = 0 THEN
        RAISE_APPLICATION_ERROR(-20009,'Only an active approving authority can approve or reject visits');
      END IF;
      :NEW.decided_at := SYSDATE;          -- automatically filled value
    END IF;
  END IF;
END;
/
-- T2: entry rules (rules 3,4,5,8) + log denied attempts
CREATE OR REPLACE TRIGGER trg_access_bi BEFORE INSERT ON access_logs FOR EACH ROW
DECLARE
  v_status visits.status%TYPE; v_from DATE; v_until DATE; v_visitor NUMBER;
  v_vloc NUMBER; v_ploc NUMBER; v_cnt NUMBER;
BEGIN
  SELECT status,valid_from,valid_until,visitor_id,location_id
    INTO v_status,v_from,v_until,v_visitor,v_vloc FROM visits WHERE visit_id=:NEW.visit_id;
  :NEW.visitor_id := v_visitor;
  IF :NEW.entry_time IS NULL THEN :NEW.entry_time := SYSDATE; END IF;
  IF pkg_ivacms.g_bulk THEN RETURN; END IF;

  SELECT COUNT(*) INTO v_cnt FROM app_users u JOIN roles r ON r.role_id=u.role_id
   WHERE u.user_id=:NEW.guard_id AND u.status='ACTIVE' AND r.role_name='GUARD';
  IF v_cnt = 0 THEN
    pkg_ivacms.log_denied(:NEW.visit_id,v_visitor,:NEW.guard_id,'Entry by inactive/non-guard user');
    RAISE_APPLICATION_ERROR(-20010,'Only an active security guard can record access');
  END IF;
  IF v_status <> 'APPROVED' THEN
    pkg_ivacms.log_denied(:NEW.visit_id,v_visitor,:NEW.guard_id,'Visit is '||v_status);
    RAISE_APPLICATION_ERROR(-20004,'Entry refused: visit is '||v_status||' (must be APPROVED)');
  END IF;
  IF SYSDATE NOT BETWEEN v_from AND v_until THEN
    pkg_ivacms.log_denied(:NEW.visit_id,v_visitor,:NEW.guard_id,'Outside validity window');
    RAISE_APPLICATION_ERROR(-20005,'Entry refused: outside the approved visit time window');
  END IF;
  SELECT location_id INTO v_ploc FROM access_points WHERE point_id=:NEW.point_id;
  IF v_ploc <> v_vloc THEN
    pkg_ivacms.log_denied(:NEW.visit_id,v_visitor,:NEW.guard_id,'Wrong access point/location');
    RAISE_APPLICATION_ERROR(-20015,'Entry refused: access point belongs to another facility');
  END IF;
END;
/
-- T3: exit rules + calculated duration
CREATE OR REPLACE TRIGGER trg_access_bu BEFORE UPDATE ON access_logs FOR EACH ROW
BEGIN
  IF :OLD.exit_time IS NOT NULL AND (:NEW.exit_time IS NULL OR :NEW.exit_time <> :OLD.exit_time) THEN
    RAISE_APPLICATION_ERROR(-20007,'Exit already recorded: access history cannot be changed');
  END IF;
  IF :NEW.exit_time IS NOT NULL AND :OLD.exit_time IS NULL THEN
    IF :NEW.exit_time < :OLD.entry_time THEN
      RAISE_APPLICATION_ERROR(-20016,'Exit time cannot be before entry time');
    END IF;
    :NEW.duration_min := ROUND((:NEW.exit_time - :OLD.entry_time)*1440,1);   -- calculated value
  END IF;
END;
/
-- T4: after exit: complete the visit automatically + alert on long stays
CREATE OR REPLACE TRIGGER trg_access_au AFTER UPDATE OF exit_time ON access_logs FOR EACH ROW
WHEN (NEW.exit_time IS NOT NULL AND OLD.exit_time IS NULL)
DECLARE v_loc NUMBER;
BEGIN
  UPDATE visits SET status='COMPLETED' WHERE visit_id=:NEW.visit_id;
  IF :NEW.duration_min > 240 THEN
    SELECT location_id INTO v_loc FROM visits WHERE visit_id=:NEW.visit_id;
    INSERT INTO alerts(alert_id,alert_type,message,location_id)
    VALUES (seq_alert.NEXTVAL,'LONG_VISIT','Visit '||:NEW.visit_id||' lasted '||:NEW.duration_min||' minutes',v_loc);
  END IF;
END;
/
-- T5: alert for every denied attempt
CREATE OR REPLACE TRIGGER trg_denied_ai AFTER INSERT ON denied_attempts FOR EACH ROW
DECLARE v_loc NUMBER;
BEGIN
  IF :NEW.visit_id IS NOT NULL THEN
    SELECT location_id INTO v_loc FROM visits WHERE visit_id=:NEW.visit_id;
  END IF;
  INSERT INTO alerts(alert_id,alert_type,message,location_id)
  VALUES (seq_alert.NEXTVAL,'DENIED_ENTRY','Denied: '||:NEW.reason||' (visit '||NVL(TO_CHAR(:NEW.visit_id),'n/a')||')',v_loc);
END;
/
-- T6: rule 9 - visitors with history cannot be deleted
CREATE OR REPLACE TRIGGER trg_visitors_bd BEFORE DELETE ON visitors FOR EACH ROW
DECLARE v_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_cnt FROM visits WHERE visitor_id=:OLD.visitor_id;
  IF v_cnt > 0 THEN
    RAISE_APPLICATION_ERROR(-20008,'Visitor '||:OLD.visitor_id||' has visit/access history and cannot be deleted');
  END IF;
END;
/
-- T7/T8: audit history (rule 10)
CREATE OR REPLACE TRIGGER trg_visits_audit AFTER INSERT OR UPDATE OR DELETE ON visits FOR EACH ROW
BEGIN
  IF pkg_ivacms.g_bulk THEN RETURN; END IF;
  INSERT INTO audit_log(audit_id,table_name,record_id,action,old_value,new_value,changed_by)
  VALUES (seq_audit.NEXTVAL,'VISITS',NVL(:NEW.visit_id,:OLD.visit_id),
          CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END,
          :OLD.status,:NEW.status,pkg_ivacms.g_user_id);
END;
/
CREATE OR REPLACE TRIGGER trg_access_audit AFTER INSERT OR UPDATE ON access_logs FOR EACH ROW
BEGIN
  IF pkg_ivacms.g_bulk THEN RETURN; END IF;
  INSERT INTO audit_log(audit_id,table_name,record_id,action,old_value,new_value,changed_by)
  VALUES (seq_audit.NEXTVAL,'ACCESS_LOGS',:NEW.log_id,CASE WHEN INSERTING THEN 'ENTRY' ELSE 'EXIT' END,
          TO_CHAR(:OLD.exit_time,'YYYY-MM-DD HH24:MI'),TO_CHAR(NVL(:NEW.exit_time,:NEW.entry_time),'YYYY-MM-DD HH24:MI'),
          NVL(pkg_ivacms.g_user_id,:NEW.guard_id));
END;
/
