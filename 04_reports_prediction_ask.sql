-- ============================================================
-- IVACMS - 04_reports_prediction_ask.sql
-- Views, reports (cursors + text charts), forecast, "ask the system" (Ollama)
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------- Read-only views (the AI may read ONLY these) ----------
CREATE OR REPLACE VIEW v_inside_now AS
SELECT l.location_id, l.location_name, vi.full_name AS visitor, h.full_name AS host_name, a.entry_time
  FROM access_logs a JOIN visits v ON v.visit_id=a.visit_id JOIN visitors vi ON vi.visitor_id=a.visitor_id
  JOIN hosts h ON h.host_id=v.host_id JOIN locations l ON l.location_id=v.location_id
 WHERE a.exit_time IS NULL;

CREATE OR REPLACE VIEW v_visit_status AS
SELECT l.location_name, v.status, COUNT(*) AS total
  FROM visits v JOIN locations l ON l.location_id=v.location_id GROUP BY l.location_name, v.status;

CREATE OR REPLACE VIEW v_top_visitors AS
SELECT vi.full_name AS visitor, COUNT(*) AS visits, RANK() OVER (ORDER BY COUNT(*) DESC) AS rnk
  FROM visits v JOIN visitors vi ON vi.visitor_id=v.visitor_id GROUP BY vi.visitor_id, vi.full_name;

CREATE OR REPLACE VIEW v_top_hosts AS
SELECT h.full_name AS host_name, h.host_type, COUNT(*) AS visits, RANK() OVER (ORDER BY COUNT(*) DESC) AS rnk
  FROM visits v JOIN hosts h ON h.host_id=v.host_id GROUP BY h.host_id, h.full_name, h.host_type;

CREATE OR REPLACE VIEW v_peak_times AS
SELECT l.location_name, TO_CHAR(a.entry_time,'DY','NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       TO_NUMBER(TO_CHAR(a.entry_time,'HH24')) AS hour_of_day, COUNT(*) AS entries
  FROM access_logs a JOIN visits v ON v.visit_id=a.visit_id JOIN locations l ON l.location_id=v.location_id
 GROUP BY l.location_name, TO_CHAR(a.entry_time,'DY','NLS_DATE_LANGUAGE=ENGLISH'), TO_NUMBER(TO_CHAR(a.entry_time,'HH24'));

CREATE OR REPLACE VIEW v_denied AS
SELECT d.attempt_time, d.reason, vi.full_name AS visitor, u.username AS guard
  FROM denied_attempts d LEFT JOIN visitors vi ON vi.visitor_id=d.visitor_id LEFT JOIN app_users u ON u.user_id=d.guard_id;

CREATE OR REPLACE VIEW v_daily_visits AS
SELECT v.location_id, TRUNC(a.entry_time) AS dt, COUNT(*) AS n
  FROM access_logs a JOIN visits v ON v.visit_id=a.visit_id GROUP BY v.location_id, TRUNC(a.entry_time);

CREATE OR REPLACE VIEW v_avg_duration AS
SELECT l.location_name, ROUND(AVG(a.duration_min),1) AS avg_minutes, COUNT(*) AS visits
  FROM access_logs a JOIN visits v ON v.visit_id=a.visit_id JOIN locations l ON l.location_id=v.location_id
 WHERE a.duration_min IS NOT NULL GROUP BY l.location_name;

-- ---------- Reports package (Option B interface: one procedure per action) ----------
CREATE OR REPLACE PACKAGE pkg_reports AS
  PROCEDURE inside_now;
  PROCEDURE status_summary;
  PROCEDURE top_visitors(p_n NUMBER DEFAULT 10);
  PROCEDURE top_hosts(p_n NUMBER DEFAULT 10);
  PROCEDURE peak_hours(p_location_id NUMBER);
  PROCEDURE denied_attempts;
  PROCEDURE chart_daily(p_location_id NUMBER, p_days NUMBER DEFAULT 14);
END pkg_reports;
/
CREATE OR REPLACE PACKAGE BODY pkg_reports AS
  FUNCTION bar(p_val NUMBER, p_max NUMBER) RETURN VARCHAR2 IS
  BEGIN RETURN RPAD('#', GREATEST(1, ROUND(30*p_val/NULLIF(p_max,0))), '#'); END;

  PROCEDURE inside_now IS
    CURSOR c IS SELECT * FROM v_inside_now ORDER BY location_name, entry_time;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== VISITORS CURRENTLY INSIDE ===');
    FOR r IN c LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.location_name,34)||RPAD(r.visitor,22)||' visiting '||RPAD(r.host_name,12)||
                           ' since '||TO_CHAR(r.entry_time,'HH24:MI'));
    END LOOP;
    IF c%ROWCOUNT = 0 THEN DBMS_OUTPUT.PUT_LINE('(nobody inside)'); END IF;
  END;

  PROCEDURE status_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== VISITS BY STATUS ===');
    FOR r IN (SELECT status, SUM(total) t FROM v_visit_status GROUP BY status ORDER BY t DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.status,10)||LPAD(r.t,7)||'  '||bar(r.t,(SELECT SUM(total) FROM v_visit_status)));
    END LOOP;
  END;

  PROCEDURE top_visitors(p_n NUMBER DEFAULT 10) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== MOST FREQUENT VISITORS ===');
    FOR r IN (SELECT * FROM v_top_visitors WHERE rnk <= p_n ORDER BY rnk, visitor) LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(r.rnk,3)||'. '||RPAD(r.visitor,28)||LPAD(r.visits,5));
    END LOOP;
  END;

  PROCEDURE top_hosts(p_n NUMBER DEFAULT 10) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== MOST VISITED PEOPLE ===');
    FOR r IN (SELECT * FROM v_top_hosts WHERE rnk <= p_n ORDER BY rnk, host_name) LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(r.rnk,3)||'. '||RPAD(r.host_name,16)||RPAD(r.host_type,10)||LPAD(r.visits,5));
    END LOOP;
  END;

  PROCEDURE peak_hours(p_location_id NUMBER) IS
    v_max NUMBER;
  BEGIN
    SELECT MAX(t) INTO v_max FROM (SELECT SUM(entries) t FROM v_peak_times p JOIN locations l
      ON l.location_name=p.location_name WHERE l.location_id=p_location_id GROUP BY hour_of_day);
    DBMS_OUTPUT.PUT_LINE('=== ENTRIES BY HOUR ===');
    FOR r IN (SELECT hour_of_day h, SUM(entries) t FROM v_peak_times p JOIN locations l
               ON l.location_name=p.location_name WHERE l.location_id=p_location_id
              GROUP BY hour_of_day ORDER BY 1) LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(r.h,2,'0')||'h '||LPAD(r.t,6)||' '||bar(r.t,v_max));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--- by weekday ---');
    FOR r IN (SELECT weekday w, SUM(entries) t FROM v_peak_times p JOIN locations l
               ON l.location_name=p.location_name WHERE l.location_id=p_location_id
              GROUP BY weekday ORDER BY t DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.w,4)||LPAD(r.t,6));
    END LOOP;
  END;

  PROCEDURE denied_attempts IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== DENIED / UNAUTHORIZED ATTEMPTS ===');
    FOR r IN (SELECT * FROM v_denied ORDER BY attempt_time DESC FETCH FIRST 20 ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.attempt_time,'YYYY-MM-DD HH24:MI')||'  '||RPAD(NVL(r.guard,'-'),8)||r.reason);
    END LOOP;
  END;

  PROCEDURE chart_daily(p_location_id NUMBER, p_days NUMBER DEFAULT 14) IS
    v_max NUMBER; v_anchor DATE;
  BEGIN
    SELECT MAX(dt) INTO v_anchor FROM v_daily_visits WHERE location_id=p_location_id;
    SELECT MAX(n) INTO v_max FROM v_daily_visits WHERE location_id=p_location_id AND dt > v_anchor - p_days;
    DBMS_OUTPUT.PUT_LINE('=== DAILY VISITS (last '||p_days||' days of data) ===');
    FOR r IN (SELECT dt, n FROM v_daily_visits WHERE location_id=p_location_id AND dt > v_anchor - p_days ORDER BY dt) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.dt,'YYYY-MM-DD DY')||LPAD(r.n,5)||' '||bar(r.n,v_max));
    END LOOP;
  END;
END pkg_reports;
/

-- ---------- Prediction: daily visits, 2 methods compared, best one used for warnings ----------
CREATE OR REPLACE PACKAGE pkg_forecast AS
  PROCEDURE run(p_location_id NUMBER);
END pkg_forecast;
/
CREATE OR REPLACE PACKAGE BODY pkg_forecast AS
  TYPE t_num IS TABLE OF NUMBER;

  -- least-squares line over positions lo..hi, returns slope & intercept
  PROCEDURE fit(y t_num, lo PLS_INTEGER, hi PLS_INTEGER, a OUT NUMBER, b OUT NUMBER) IS
    n NUMBER := hi-lo+1; sx NUMBER:=0; sy NUMBER:=0; sxy NUMBER:=0; sxx NUMBER:=0;
  BEGIN
    FOR i IN lo..hi LOOP sx:=sx+i; sy:=sy+y(i); sxy:=sxy+i*y(i); sxx:=sxx+i*i; END LOOP;
    b := (n*sxy - sx*sy) / NULLIF(n*sxx - sx*sx,0);
    a := (sy - NVL(b,0)*sx)/n;
  END;

  FUNCTION mavg(y t_num, hi PLS_INTEGER) RETURN NUMBER IS s NUMBER:=0;
  BEGIN FOR i IN hi-6..hi LOOP s:=s+y(i); END LOOP; RETURN s/7; END;

  PROCEDURE run(p_location_id NUMBER) IS
    v_y t_num; v_anchor DATE; v_cap NUMBER;
    a NUMBER; b NUMBER; e_ma NUMBER:=0; e_lr NUMBER:=0; mae_ma NUMBER; mae_lr NUMBER;
    v_best VARCHAR2(20); p NUMBER;
  BEGIN
    DELETE FROM visit_forecast WHERE location_id=p_location_id;
    SELECT MAX(dt) INTO v_anchor FROM v_daily_visits WHERE location_id=p_location_id;
    SELECT NVL(c.n,0) BULK COLLECT INTO v_y
      FROM (SELECT v_anchor-60+LEVEL AS dt FROM dual CONNECT BY LEVEL<=60) d
      LEFT JOIN (SELECT dt,n FROM v_daily_visits WHERE location_id=p_location_id) c ON c.dt=d.dt
     ORDER BY d.dt;
    SELECT daily_capacity INTO v_cap FROM locations WHERE location_id=p_location_id;

    -- back-test on the last 14 days (train on first 46)
    fit(v_y,1,46,a,b);
    FOR i IN 47..60 LOOP
      e_lr := e_lr + ABS(v_y(i) - (a + b*i));
      e_ma := e_ma + ABS(v_y(i) - mavg(v_y,46));
    END LOOP;
    mae_ma := ROUND(e_ma/14,2); mae_lr := ROUND(e_lr/14,2);
    v_best := CASE WHEN mae_lr < mae_ma THEN 'LINEAR_TREND' ELSE 'MOVING_AVG_7' END;
    DBMS_OUTPUT.PUT_LINE('MAE moving average = '||mae_ma||' | MAE linear trend = '||mae_lr||' -> best: '||v_best);

    -- forecast next 7 days with both methods, trained on all 60 days
    fit(v_y,1,60,a,b);
    FOR k IN 1..7 LOOP
      INSERT INTO visit_forecast(forecast_id,location_id,forecast_date,method,predicted,mae,is_best)
      VALUES (seq_forecast.NEXTVAL,p_location_id,v_anchor+k,'MOVING_AVG_7',ROUND(mavg(v_y,60),1),mae_ma,CASE WHEN v_best='MOVING_AVG_7' THEN 'Y' ELSE 'N' END);
      p := GREATEST(0, a + b*(60+k));
      INSERT INTO visit_forecast(forecast_id,location_id,forecast_date,method,predicted,mae,is_best)
      VALUES (seq_forecast.NEXTVAL,p_location_id,v_anchor+k,'LINEAR_TREND',ROUND(p,1),mae_lr,CASE WHEN v_best='LINEAR_TREND' THEN 'Y' ELSE 'N' END);
      -- use the prediction: warn when best forecast reaches 80% of capacity
      IF (CASE WHEN v_best='LINEAR_TREND' THEN p ELSE mavg(v_y,60) END) >= 0.8*v_cap THEN
        INSERT INTO alerts(alert_id,alert_type,message,location_id)
        VALUES (seq_alert.NEXTVAL,'FORECAST_HIGH','Expected visits near capacity on '||TO_CHAR(v_anchor+k,'YYYY-MM-DD'),p_location_id);
      END IF;
    END LOOP;
    COMMIT;
    FOR r IN (SELECT forecast_date, method, predicted FROM visit_forecast
               WHERE location_id=p_location_id AND is_best='Y' ORDER BY forecast_date) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.forecast_date,'YYYY-MM-DD DY')||'  '||r.method||'  '||r.predicted);
    END LOOP;
  END;
END pkg_forecast;
/

-- ---------- "Ask your system": plain-English questions, AI reads ONLY the views above ----------
-- One-time, as SYS (allow the schema to call the local Ollama server):
-- BEGIN DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(host=>'localhost', lower_port=>11434, upper_port=>11434,
--   ace=>xs$ace_type(privilege_list=>xs$name_list('connect','resolve'), principal_name=>'IVACMS', principal_type=>xs_acl.ptype_db)); END;
-- Local model:  ollama pull llama3.2   (free)
CREATE OR REPLACE PACKAGE pkg_ask AS
  PROCEDURE ask(p_question VARCHAR2);
END pkg_ask;
/
CREATE OR REPLACE PACKAGE BODY pkg_ask AS
  c_url   CONSTANT VARCHAR2(100) := 'http://localhost:11434/api/generate';
  c_model CONSTANT VARCHAR2(30)  := 'llama3.2';

  FUNCTION build_context(p_q VARCHAR2) RETURN CLOB IS
    q VARCHAR2(600) := LOWER(p_q); v CLOB := ' ';
  BEGIN
    IF q LIKE '%inside%' OR q LIKE '%currently%' OR q LIKE '%now%' THEN
      v := v||'VISITORS INSIDE NOW (location|visitor|host|entry):'||CHR(10);
      FOR r IN (SELECT * FROM v_inside_now WHERE ROWNUM<=50) LOOP
        v := v||r.location_name||'|'||r.visitor||'|'||r.host_name||'|'||TO_CHAR(r.entry_time,'YYYY-MM-DD HH24:MI')||CHR(10);
      END LOOP;
    END IF;
    IF q LIKE '%approv%' OR q LIKE '%reject%' OR q LIKE '%pending%' OR q LIKE '%status%' THEN
      v := v||'VISITS BY STATUS (location|status|total):'||CHR(10);
      FOR r IN (SELECT * FROM v_visit_status) LOOP v := v||r.location_name||'|'||r.status||'|'||r.total||CHR(10); END LOOP;
    END IF;
    IF q LIKE '%frequent%' OR q LIKE '%most often%' OR q LIKE '%visitor%' THEN
      v := v||'TOP VISITORS (name|visits):'||CHR(10);
      FOR r IN (SELECT * FROM v_top_visitors WHERE rnk<=10 ORDER BY rnk) LOOP v := v||r.visitor||'|'||r.visits||CHR(10); END LOOP;
    END IF;
    IF q LIKE '%most visited%' OR q LIKE '%receive%' OR q LIKE '%host%' OR q LIKE '%inmate%' OR q LIKE '%resident%' THEN
      v := v||'MOST VISITED PEOPLE (name|type|visits):'||CHR(10);
      FOR r IN (SELECT * FROM v_top_hosts WHERE rnk<=10 ORDER BY rnk) LOOP v := v||r.host_name||'|'||r.host_type||'|'||r.visits||CHR(10); END LOOP;
    END IF;
    IF q LIKE '%peak%' OR q LIKE '%busy%' OR q LIKE '%hour%' OR q LIKE '%day%' THEN
      v := v||'PEAK ENTRIES (location|weekday|hour|entries):'||CHR(10);
      FOR r IN (SELECT * FROM v_peak_times ORDER BY entries DESC FETCH FIRST 15 ROWS ONLY) LOOP
        v := v||r.location_name||'|'||r.weekday||'|'||r.hour_of_day||'|'||r.entries||CHR(10); END LOOP;
    END IF;
    IF q LIKE '%denied%' OR q LIKE '%unauthor%' OR q LIKE '%refus%' THEN
      v := v||'DENIED ATTEMPTS (time|guard|reason):'||CHR(10);
      FOR r IN (SELECT * FROM v_denied ORDER BY attempt_time DESC FETCH FIRST 20 ROWS ONLY) LOOP
        v := v||TO_CHAR(r.attempt_time,'YYYY-MM-DD HH24:MI')||'|'||r.guard||'|'||r.reason||CHR(10); END LOOP;
    END IF;
    IF q LIKE '%duration%' OR q LIKE '%how long%' OR q LIKE '%average%' THEN
      v := v||'AVERAGE VISIT DURATION (location|minutes|visits):'||CHR(10);
      FOR r IN (SELECT * FROM v_avg_duration) LOOP v := v||r.location_name||'|'||r.avg_minutes||'|'||r.visits||CHR(10); END LOOP;
    END IF;
    RETURN v;
  END;

  PROCEDURE ask(p_question VARCHAR2) IS
    v_ctx CLOB; v_prompt CLOB; v_body CLOB; v_resp CLOB := ' '; v_buf VARCHAR2(32000);
    req UTL_HTTP.REQ; res UTL_HTTP.RESP; v_ans VARCHAR2(4000);
  BEGIN
    v_ctx := build_context(p_question);
    IF DBMS_LOB.GETLENGTH(v_ctx) <= 1 THEN
      v_ans := 'I can only answer from the system data (inside now, statuses, frequent visitors, most visited people, peak times, denied attempts, durations). I do not have data for that question.';
      DBMS_OUTPUT.PUT_LINE(v_ans);
    ELSE
      v_prompt := 'You are the IVACMS assistant. Answer the question using ONLY the data below. '||
                  'If the answer is not in the data, say you do not know. Never invent information. Be short.'||CHR(10)||
                  'DATA:'||CHR(10)||v_ctx||CHR(10)||'QUESTION: '||p_question;
      SELECT JSON_OBJECT('model' VALUE c_model, 'prompt' VALUE v_prompt, 'stream' VALUE 'false' FORMAT JSON RETURNING CLOB)
        INTO v_body FROM dual;
      BEGIN
        UTL_HTTP.SET_BODY_CHARSET('UTF-8');
        req := UTL_HTTP.BEGIN_REQUEST(c_url,'POST','HTTP/1.1');
        UTL_HTTP.SET_HEADER(req,'Content-Type','application/json');
        UTL_HTTP.SET_HEADER(req,'Transfer-Encoding','chunked');
        FOR i IN 0..CEIL(DBMS_LOB.GETLENGTH(v_body)/4000)-1 LOOP
          UTL_HTTP.WRITE_TEXT(req, DBMS_LOB.SUBSTR(v_body,4000,i*4000+1));
        END LOOP;
        res := UTL_HTTP.GET_RESPONSE(req);
        BEGIN
          LOOP UTL_HTTP.READ_TEXT(res,v_buf,32000); v_resp := v_resp||v_buf; END LOOP;
        EXCEPTION WHEN UTL_HTTP.END_OF_BODY THEN NULL; END;
        UTL_HTTP.END_RESPONSE(res);
        v_ans := JSON_VALUE(v_resp,'$.response' RETURNING VARCHAR2(4000));
        DBMS_OUTPUT.PUT_LINE('AI answer: '||v_ans);
      EXCEPTION WHEN OTHERS THEN
        v_ans := 'AI model unavailable ('||SQLERRM||'). Data found:'||CHR(10)||DBMS_LOB.SUBSTR(v_ctx,3000,1);
        DBMS_OUTPUT.PUT_LINE(v_ans);
      END;
    END IF;
    INSERT INTO ask_log(ask_id,question,answer) VALUES (seq_ask.NEXTVAL,SUBSTR(p_question,1,500),SUBSTR(v_ans,1,4000));
    COMMIT;
  END;
END pkg_ask;
/
