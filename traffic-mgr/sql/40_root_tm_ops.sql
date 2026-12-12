-- =============================================================================
-- 40_root_tm_ops.sql
-- Connect as C##TM_OPS to CDB root (localhost:1521/FREE)
-- TM_OPS package: create/drop replica PDBs, reconcile desired vs actual
-- =============================================================================

CREATE OR REPLACE PACKAGE tm_ops IS
  FUNCTION  actual_replicas RETURN NUMBER;
  PROCEDURE clone_replica(p_slot IN NUMBER);
  PROCEDURE drop_replica(p_slot IN NUMBER);
  PROCEDURE reconcile;
END tm_ops;
/

CREATE OR REPLACE PACKAGE BODY tm_ops IS

  -- ---------------------------------------------------------------------------
  -- actual_replicas: count ACTIVE rows in TM_PRIMARY's replica table
  -- Using the replica table (not v$pdbs) is authoritative and consistent.
  -- ---------------------------------------------------------------------------
  FUNCTION actual_replicas RETURN NUMBER IS
    v_cnt NUMBER;
  BEGIN
    EXECUTE IMMEDIATE
      'SELECT COUNT(*) FROM tm.replica@TM_PRIMARY_LINK WHERE status=''ACTIVE'''
      INTO v_cnt;
    RETURN v_cnt;
  END actual_replicas;

  -- ---------------------------------------------------------------------------
  -- clone_replica: CREATE PLUGGABLE DATABASE TM_REPn FROM TM_PRIMARY
  -- ---------------------------------------------------------------------------
  PROCEDURE clone_replica(p_slot IN NUMBER) IS
    v_name  VARCHAR2(20) := 'TM_REP' || p_slot;
    v_path  VARCHAR2(200);
    v_cnt   NUMBER;
  BEGIN
    -- Skip if already open
    SELECT COUNT(*) INTO v_cnt FROM v$pdbs WHERE name = v_name;
    IF v_cnt > 0 THEN RETURN; END IF;

    v_path := '/opt/oracle/oradata/FREE/' || v_name || '/';

    EXECUTE IMMEDIATE
      'CREATE PLUGGABLE DATABASE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name)
      || ' FROM TM_PRIMARY FILE_NAME_CONVERT='
      || '(''/opt/oracle/oradata/FREE/TM_PRIMARY/'','
      || ''''  || v_path || ''')';

    EXECUTE IMMEDIATE
      'ALTER PLUGGABLE DATABASE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name) || ' OPEN';

    EXECUTE IMMEDIATE
      'ALTER PLUGGABLE DATABASE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name)
      || ' SAVE STATE';

    -- Mark ACTIVE in the primary's REPLICA table over the DB link
    EXECUTE IMMEDIATE
      'UPDATE tm.replica@TM_PRIMARY_LINK '
      || 'SET status=''ACTIVE'', last_heartbeat=SYSTIMESTAMP '
      || 'WHERE pdb_name=''' || v_name || '''';
    COMMIT;

  EXCEPTION
    WHEN OTHERS THEN
      -- Log and silently continue; reconciler will retry next cycle
      DBMS_OUTPUT.PUT_LINE('clone_replica '||p_slot||' failed: '||SQLERRM);
  END clone_replica;

  -- ---------------------------------------------------------------------------
  -- drop_replica: close and drop TM_REPn, mark REMOVED in primary
  -- ---------------------------------------------------------------------------
  PROCEDURE drop_replica(p_slot IN NUMBER) IS
    v_name VARCHAR2(20) := 'TM_REP' || p_slot;
    v_cnt  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM v$pdbs WHERE name = v_name;
    IF v_cnt = 0 THEN RETURN; END IF;

    EXECUTE IMMEDIATE
      'ALTER PLUGGABLE DATABASE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name)
      || ' CLOSE IMMEDIATE';

    EXECUTE IMMEDIATE
      'DROP PLUGGABLE DATABASE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(v_name)
      || ' INCLUDING DATAFILES';

    EXECUTE IMMEDIATE
      'UPDATE tm.replica@TM_PRIMARY_LINK '
      || 'SET status=''REMOVED'' '
      || 'WHERE pdb_name=''' || v_name || '''';
    COMMIT;

  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('drop_replica '||p_slot||' failed: '||SQLERRM);
  END drop_replica;

  -- ---------------------------------------------------------------------------
  -- reconcile: compare desired (from latest SCALING_DECISION) with actual
  -- Step 1: drop any DRAINING replica (slot > 1) whose queue is empty
  -- Step 2: compare actual vs desired, clone or drain by one per cycle
  -- TM_REP1 (slot 1) is the protected baseline — never drained
  -- ---------------------------------------------------------------------------
  PROCEDURE reconcile IS
    v_desired  NUMBER;
    v_actual   NUMBER;
    v_slot     NUMBER;
    v_qcount   NUMBER;
    v_status   VARCHAR2(20);
  BEGIN
    -- Step 1: drop DRAINING replicas (slots 2-4) whose queues are empty
    FOR i IN 2..4 LOOP
      BEGIN
        EXECUTE IMMEDIATE
          'SELECT status FROM tm.replica@TM_PRIMARY_LINK WHERE pdb_name=''TM_REP'||i||''''
          INTO v_status;
        IF v_status = 'DRAINING' THEN
          EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM tm.request_queue@TM_PRIMARY_LINK rq '
            || 'JOIN tm.replica@TM_PRIMARY_LINK r ON r.replica_id=rq.replica_id '
            || 'WHERE r.pdb_name=''TM_REP'||i||''' AND rq.status IN (''QUEUED'',''RUNNING'')'
            INTO v_qcount;
          IF v_qcount = 0 THEN
            drop_replica(i);
          END IF;
        END IF;
      EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
      END;
    END LOOP;

    -- Step 2: compare desired vs actual and close one gap
    v_actual := actual_replicas;
    BEGIN
      SELECT desired_replicas INTO v_desired
      FROM   scaling_decision@TM_PRIMARY_LINK
      WHERE  decided_at = (SELECT MAX(decided_at) FROM scaling_decision@TM_PRIMARY_LINK);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_desired := 1;
    END;

    IF v_actual < v_desired THEN
      -- Provision the first REMOVED slot
      EXECUTE IMMEDIATE
        'SELECT MIN(SUBSTR(pdb_name,7)) FROM tm.replica@TM_PRIMARY_LINK '
        || 'WHERE status=''REMOVED'''
        INTO v_slot;
      IF v_slot IS NOT NULL THEN
        EXECUTE IMMEDIATE
          'UPDATE tm.replica@TM_PRIMARY_LINK '
          || 'SET status=''PROVISIONING'' WHERE pdb_name=''TM_REP'||v_slot||'''';
        COMMIT;
        clone_replica(v_slot);
      END IF;

    ELSIF v_actual > v_desired THEN
      -- Drain highest ACTIVE slot that is NOT the baseline (slot > 1)
      EXECUTE IMMEDIATE
        'SELECT MAX(TO_NUMBER(SUBSTR(pdb_name,7))) FROM tm.replica@TM_PRIMARY_LINK '
        || 'WHERE status=''ACTIVE'' AND TO_NUMBER(SUBSTR(pdb_name,7)) > 1'
        INTO v_slot;
      IF v_slot IS NOT NULL THEN
        EXECUTE IMMEDIATE
          'UPDATE tm.replica@TM_PRIMARY_LINK '
          || 'SET status=''DRAINING'' WHERE pdb_name=''TM_REP'||v_slot||'''';
        COMMIT;
        -- Drop immediately if queue is already empty
        EXECUTE IMMEDIATE
          'SELECT COUNT(*) FROM tm.request_queue@TM_PRIMARY_LINK rq '
          || 'JOIN tm.replica@TM_PRIMARY_LINK r ON r.replica_id=rq.replica_id '
          || 'WHERE r.pdb_name=''TM_REP'||v_slot||''' AND rq.status IN (''QUEUED'',''RUNNING'')'
          INTO v_qcount;
        IF v_qcount = 0 THEN
          drop_replica(v_slot);
        END IF;
      END IF;
    END IF;
  END reconcile;

END tm_ops;
/

-- ============================================================
-- Scheduler job in root CDB for the reconciler
-- ============================================================
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TM_RECONCILE',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN tm_ops.reconcile; END;',
    repeat_interval => 'FREQ=SECONDLY;INTERVAL=20',
    enabled         => TRUE,
    auto_drop       => FALSE,
    comments        => 'Reconciles desired vs actual replica PDB count'
  );
  DBMS_OUTPUT.PUT_LINE('TM_RECONCILE job created and enabled.');
END;
/

-- ============================================================
-- DB link back to TM_PRIMARY (needed by TM_OPS to update replica table)
-- Run as C##TM_OPS in CDB root
-- ============================================================
CREATE DATABASE LINK tm_primary_link
  CONNECT TO TM IDENTIFIED BY "ChangeMe_123"
  USING '(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVICE_NAME=TM_PRIMARY)))';
