
-- =====================================================================
-- JailWatch | 09_pkg_ai.sql (run as JAILWATCH)
-- Allows users to ask questions about JailWatch in normal language.
-- A free local AI model (Ollama) uses JailWatch data to answer.
--
-- How it works:
--   * build_context gets information only from the read-only v_ai_* views.
--   * The AI model does not connect to the database or run SQL queries.
--   * It receives a text summary of the available JailWatch data.
--   * The prompt tells the model not to guess or use outside information.
--   * Temperature is set to 0 for more consistent answers.
--   * Questions and answers are saved in AI_QUERY_LOG for history.
--
-- Before using this package, start Ollama on your PC:
--   ollama serve
--   ollama pull llama3.2:3b
--
-- If Oracle runs in Docker and Ollama runs on your computer, set:
--   EXEC ai_pkg.set_endpoint(
--     'http://host.docker.internal:11434/api/generate', 'llama3.2:3b');
-- =====================================================================
SET DEFINE OFF

CREATE OR REPLACE PACKAGE ai_pkg AS
  PROCEDURE set_endpoint (p_url IN VARCHAR2, p_model IN VARCHAR2 DEFAULT NULL);
  FUNCTION  build_context (p_question IN VARCHAR2) RETURN CLOB;
  FUNCTION  ask (p_question IN VARCHAR2) RETURN CLOB;
  FUNCTION  model_name RETURN VARCHAR2;
END ai_pkg;
/

CREATE OR REPLACE PACKAGE BODY ai_pkg AS
  g_url    VARCHAR2(300) := 'http://localhost:11434/api/generate';
  g_model  VARCHAR2(60)  := 'llama3.2:3b';
  g_views  VARCHAR2(400);

  -- Sets the Ollama API address and the model to use.
  PROCEDURE set_endpoint (p_url IN VARCHAR2, p_model IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    g_url   := p_url;
    g_model := NVL(p_model, g_model);
  END;

  -- Returns the name of the AI model currently selected.
  FUNCTION model_name RETURN VARCHAR2 IS BEGIN RETURN g_model; END;

  -- Adds one line of text to the context sent to the AI model.
  PROCEDURE add (p_ctx IN OUT NOCOPY CLOB, p_line IN VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(p_ctx, LENGTH(p_line || CHR(10)), p_line || CHR(10));
  END;

  -- Collects relevant information from the read-only AI views.
  FUNCTION build_context (p_question IN VARCHAR2) RETURN CLOB IS
    l_ctx  CLOB;
    l_q    VARCHAR2(1000) := UPPER(p_question);
    l_hits PLS_INTEGER := 0;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_ctx, TRUE);

    -- List the views that provide data to the AI assistant.
    g_views := 'v_ai_national_summary,v_ai_state_summary,v_ai_facility_snapshot,v_ai_open_alerts,' ||
               'v_ai_yearly_trend,v_ai_weekday_pattern,v_ai_data_quality';

    -- Add a summary of the national jail population.
    add(l_ctx, '## NATIONAL SUMMARY (v_ai_national_summary)');
    FOR r IN (SELECT * FROM v_ai_national_summary) LOOP
      add(l_ctx, 'data_as_of=' || TO_CHAR(r.data_as_of, 'YYYY-MM-DD') ||
        '; jails_in_dataset=' || r.jails_in_dataset || '; active_local_jails=' || r.active_local_jails ||
        '; people_in_active_jails=' || r.people_in_active_jails ||
        '; jails_at_or_over_capacity=' || r.jails_at_or_over_capacity ||
        '; jails_at_90pct_or_more=' || r.jails_at_90pct_or_more || '; open_alerts=' || r.open_alerts ||
        '; panel_jails=' || r.panel_jails ||
        '; panel_population_change_since_jan2021_pct=' || r.panel_change_since_jan2021_pct);
    END LOOP;

    -- Add population and other statistics for each state.
    add(l_ctx, '## STATES (v_ai_state_summary) columns: state|name|active_jails|people|avg_occupancy_pct|' ||
               'jails_over_100pct|jails_over_90pct|open_alerts|panel_change_since_jan2021_pct|interpolated_days_pct');
    FOR r IN (SELECT * FROM v_ai_state_summary ORDER BY state_code) LOOP
      add(l_ctx, r.state_code || '|' || r.state_name || '|' || r.active_jails || '|' || r.total_population || '|' ||
                 r.avg_occupancy_pct || '|' || r.jails_over_100 || '|' || r.jails_over_90 || '|' ||
                 r.open_alerts || '|' || NVL(TO_CHAR(r.panel_change_since_jan2021_pct), 'n/a') || '|' ||
                 r.interpolated_pct);
    END LOOP;

    -- Add details about jails mentioned in the question, along with
    -- the 15 fullest jails and the 10 with the highest forecast occupancy.
    add(l_ctx, '## JAILS (v_ai_facility_snapshot) columns: roster_id|name|state|status|latest_date|people|' ||
               'capacity|capacity_source|occupancy_pct|avg_30d|change_1y_pct|open_alerts|forecast_date|' ||
               'forecast_people|forecast_occupancy_pct|forecast_method');
    FOR r IN (
      SELECT * FROM (
        SELECT v.*, 1 AS grp, 0 AS rk FROM v_ai_facility_snapshot v
         WHERE LENGTH(v.facility_name) >= 4
           AND INSTR(l_q, UPPER(v.facility_name)) > 0
        UNION ALL
        SELECT v.*, 2, ROW_NUMBER() OVER (ORDER BY v.occupancy_pct DESC NULLS LAST)
          FROM v_ai_facility_snapshot v WHERE v.status = 'ACTIVE' AND v.facility_type = 'LOCAL'
        UNION ALL
        SELECT v.*, 3, ROW_NUMBER() OVER (ORDER BY v.forecast_occupancy_pct DESC NULLS LAST)
          FROM v_ai_facility_snapshot v WHERE v.forecast_occupancy_pct IS NOT NULL)
       WHERE grp = 1 OR (grp = 2 AND rk <= 15) OR (grp = 3 AND rk <= 10)
       ORDER BY grp, rk)
    LOOP
      l_hits := l_hits + 1;
      EXIT WHEN l_hits > 60;
      add(l_ctx, r.roster_id || '|' || r.facility_name || '|' || r.state_code || '|' || r.status || '|' ||
                 TO_CHAR(r.latest_count_date, 'YYYY-MM-DD') || '|' || r.latest_population || '|' ||
                 r.capacity || '|' || r.capacity_source || '|' || r.occupancy_pct || '|' || r.avg_pop_30d || '|' ||
                 NVL(TO_CHAR(r.change_1y_pct), 'n/a') || '|' || r.open_alerts || '|' ||
                 NVL(TO_CHAR(r.forecast_date, 'YYYY-MM-DD'), 'n/a') || '|' ||
                 NVL(TO_CHAR(r.forecast_population), 'n/a') || '|' ||
                 NVL(TO_CHAR(r.forecast_occupancy_pct), 'n/a') || '|' || NVL(r.forecast_method, 'n/a'));
    END LOOP;

    -- Show how many open alerts exist for each alert type.
    add(l_ctx, '## OPEN ALERTS BY TYPE (v_ai_open_alerts)');
    FOR r IN (SELECT rule_code, severity, COUNT(*) c FROM v_ai_open_alerts GROUP BY rule_code, severity ORDER BY 3 DESC) LOOP
      add(l_ctx, r.rule_code || ' (' || r.severity || '): ' || r.c);
    END LOOP;

    -- Include alerts for jails specifically mentioned in the question.
    FOR r IN (SELECT a.* FROM v_ai_open_alerts a
               WHERE EXISTS (SELECT 1 FROM v_ai_facility_snapshot v
                              WHERE v.roster_id = a.roster_id AND LENGTH(v.facility_name) >= 4
                                AND INSTR(l_q, UPPER(v.facility_name)) > 0)
               FETCH FIRST 20 ROWS ONLY) LOOP
      add(l_ctx, 'alert #' || r.alert_id || ' ' || r.rule_code || ' ' || r.roster_id || ' ' ||
                 TO_CHAR(r.alert_date, 'YYYY-MM-DD') || ': ' || r.message);
    END LOOP;

    -- Add the yearly average population for the fixed group of jails.
    add(l_ctx, '## YEARLY AVERAGE POPULATION OF THE FIXED PANEL OF JAILS (v_ai_yearly_trend)');
    FOR r IN (SELECT * FROM v_ai_yearly_trend ORDER BY year) LOOP
      add(l_ctx, r.year || ': ' || r.avg_daily_population_panel);
    END LOOP;

    -- Add average admissions and releases for each day of the week.
    add(l_ctx, '## AVERAGE ADMISSIONS / RELEASES PER JAIL BY WEEKDAY (v_ai_weekday_pattern)');
    FOR r IN (SELECT * FROM v_ai_weekday_pattern ORDER BY day_order) LOOP
      add(l_ctx, r.day_name || ': admissions ' || r.avg_admissions || ', releases ' || r.avg_releases);
    END LOOP;

    -- Show data cleaning results from the most recent load.
    add(l_ctx, '## DATA CLEANING OF THE LAST LOAD (v_ai_data_quality)');
    FOR r IN (SELECT * FROM v_ai_data_quality WHERE rows_affected > 0 ORDER BY rows_affected DESC) LOOP
      add(l_ctx, r.rule_type || ' ' || r.rule_code || ': ' || r.rows_affected || ' rows');
    END LOOP;
    RETURN l_ctx;
  END build_context;

  -- Sends the prepared request to Ollama and returns its response.
  FUNCTION http_post (p_body IN CLOB) RETURN CLOB IS
    l_req   UTL_HTTP.REQ;
    l_resp  UTL_HTTP.RESP;
    l_buf   VARCHAR2(32767);
    l_out   CLOB;
    l_pos   PLS_INTEGER := 1;
    l_len   PLS_INTEGER := DBMS_LOB.GETLENGTH(p_body);
  BEGIN
    UTL_HTTP.SET_TRANSFER_TIMEOUT(300);
    l_req := UTL_HTTP.BEGIN_REQUEST(g_url, 'POST', 'HTTP/1.1');
    UTL_HTTP.SET_BODY_CHARSET(l_req, 'UTF-8');
    UTL_HTTP.SET_HEADER(l_req, 'Content-Type', 'application/json; charset=utf-8');
    UTL_HTTP.SET_HEADER(l_req, 'Transfer-Encoding', 'chunked');

    -- Send the request in smaller pieces.
    WHILE l_pos <= l_len LOOP
      UTL_HTTP.WRITE_TEXT(l_req, DBMS_LOB.SUBSTR(p_body, 8000, l_pos));
      l_pos := l_pos + 8000;
    END LOOP;

    -- Receive the response from Ollama.
    l_resp := UTL_HTTP.GET_RESPONSE(l_req);
    DBMS_LOB.CREATETEMPORARY(l_out, TRUE);
    BEGIN
      LOOP
        UTL_HTTP.READ_TEXT(l_resp, l_buf, 8000);
        DBMS_LOB.WRITEAPPEND(l_out, LENGTH(l_buf), l_buf);
      END LOOP;
    EXCEPTION WHEN UTL_HTTP.END_OF_BODY THEN
      UTL_HTTP.END_RESPONSE(l_resp);
    END;

    -- Raise an error if Ollama does not return a successful response.
    IF l_resp.status_code <> 200 THEN
      err_pkg.raise_error(-20090, 'Ollama answered HTTP ' || l_resp.status_code || ': ' ||
                                  DBMS_LOB.SUBSTR(l_out, 300, 1));
    END IF;
    RETURN l_out;
  END http_post;

  -- Checks the user's question, sends it to the AI model, and saves the answer.
  FUNCTION ask (p_question IN VARCHAR2) RETURN CLOB IS
    l_prompt  CLOB;
    l_body    JSON_OBJECT_T := JSON_OBJECT_T();
    l_opts    JSON_OBJECT_T := JSON_OBJECT_T();
    l_raw     CLOB;
    l_answer  CLOB;
    l_err     VARCHAR2(4000);

    -- Saves the question and answer in a separate transaction.
    PROCEDURE log_q (p_status VARCHAR2, p_answer CLOB) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
      INSERT INTO ai_query_log (user_id, question, answer, model_name, views_used, status)
      VALUES (sec_pkg.current_user_id, SUBSTR(p_question, 1, 1000), p_answer, g_model, g_views, p_status);
      COMMIT;
    END;
  BEGIN
    -- Make sure the user has permission to use the AI assistant.
    sec_pkg.require('ASK_AI');

    -- Check that the question has an acceptable length.
    IF p_question IS NULL OR LENGTH(TRIM(p_question)) < 5 OR LENGTH(p_question) > 500 THEN
      err_pkg.raise_error(-20091, 'Please type a question between 5 and 500 characters.');
    END IF;

    -- Prepare instructions that tell the AI how to answer questions.
    l_prompt :=
      'You are JailWatch Assistant. Answer the QUESTION using ONLY the DATA below. ' ||
      'DATA comes from read-only views of the JailWatch database (daily US jail populations, ' ||
      'source: Jail Data Initiative).' || CHR(10) ||
      'Rules:' || CHR(10) ||
      '1. Use only names and numbers that appear in DATA. No outside knowledge, no guessing, no invented numbers.' || CHR(10) ||
      '2. If DATA does not contain the answer, reply: "I cannot answer that from the JailWatch data." ' ||
      'and say what data would be needed.' || CHR(10) ||
      '3. Give the data date (data_as_of) when you give current figures.' || CHR(10) ||
      '4. capacity = rated capacity if set, otherwise BASELINE_P95 (95th percentile of the jail''s own last 365 days). ' ||
      'Say this when you talk about occupancy.' || CHR(10) ||
      '5. At most 6 short sentences. Plain English.' || CHR(10) || CHR(10) ||
      'DATA:' || CHR(10);

    -- Add the database information and the user's question to the prompt.
    DBMS_LOB.APPEND(l_prompt, build_context(p_question));
    DBMS_LOB.APPEND(l_prompt, TO_CLOB(CHR(10) || 'QUESTION: ' || p_question || CHR(10) || 'ANSWER:'));

    -- Set the model options and prepare the JSON request.
    l_opts.put('temperature', 0);
    l_opts.put('num_ctx', 8192);
    l_body.put('model', g_model);
    l_body.put('prompt', l_prompt);
    l_body.put('stream', FALSE);
    l_body.put('options', l_opts);

    -- Send the request and handle any connection errors.
    BEGIN
      l_raw := http_post(l_body.to_clob);
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -20090 THEN RAISE; END IF;
        l_err := SQLERRM || ' ' || UTL_HTTP.GET_DETAILED_SQLERRM;
        log_q('ERROR', TO_CLOB(l_err));
        err_pkg.raise_error(-20090, 'The AI model is not reachable at ' || g_url ||
          '. Start Ollama (ollama serve), pull the model (ollama pull ' || g_model ||
          ') and check the network ACL in 00_setup_as_sys.sql. Detail: ' || SUBSTR(l_err, 1, 300));
    END;

    -- Extract the AI answer, save it, and return it to the user.
    l_answer := JSON_OBJECT_T.parse(l_raw).get_clob('response');
    log_q('OK', l_answer);
    RETURN l_answer;
  END ask;
END ai_pkg;
/
