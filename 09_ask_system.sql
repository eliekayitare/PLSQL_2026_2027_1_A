-- 09_ask_system.sql
-- Author: GAJU Belyse | ID: 28915
-- EcoTrail: National Park Visitation & Seasonal Trend Analyzer

CREATE OR REPLACE VIEW v_ai_national_monthly AS
SELECT stat_month, total_visits FROM v_national_monthly;

CREATE OR REPLACE VIEW v_ai_national_yearly AS
SELECT stat_year, total_visits FROM v_national_yearly;

CREATE OR REPLACE PACKAGE pkg_ask AS
  PROCEDURE ask(p_user_id NUMBER, p_question VARCHAR2);
END pkg_ask;
/
CREATE OR REPLACE PACKAGE BODY pkg_ask AS
  c_url   CONSTANT VARCHAR2(100) := 'http://localhost:11434/api/generate';
  c_model CONSTANT VARCHAR2(50)  := 'llama3.2:1b';

  FUNCTION esc(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(p,
             '\', '\\'), '"', '\"'), CHR(10), '\n'), CHR(13), ''), CHR(9), ' ');
  END esc;

  -- the only data the AI sees: rows from the v_ai_ views
  FUNCTION build_context(p_q VARCHAR2) RETURN VARCHAR2 IS
    v      VARCHAR2(20000);
    v_str  VARCHAR2(1000) := REGEXP_REPLACE(UPPER(p_q), '[^A-Z]', ' ');
    v_tok  VARCHAR2(100);
    v_cnt  NUMBER;
    v_done VARCHAR2(200) := ',';
    v_nump NUMBER := 0;
    i      NUMBER := 1;
  BEGIN
    v := 'TOP 20 PARKS BY TOTAL VISITS SINCE 1979 (park_code, total_visits, rank):' || CHR(10);
    FOR r IN (SELECT park_code, total_visits, rank_no FROM v_ai_top_parks ORDER BY rank_no) LOOP
      v := v || r.park_code || ', ' || r.total_visits || ', rank ' || r.rank_no || CHR(10);
    END LOOP;

    -- facts worked out by Oracle, so the model only has to read them
    FOR r IN (SELECT stat_month, total_visits FROM v_ai_national_monthly
               ORDER BY total_visits DESC FETCH FIRST 1 ROWS ONLY) LOOP
      v := v || 'ANSWER FACT: the BUSIEST month nationally (highest visits) is month '
             || r.stat_month || ' with ' || r.total_visits || ' visits.' || CHR(10);
    END LOOP;
    FOR r IN (SELECT stat_month, total_visits FROM v_ai_national_monthly
               ORDER BY total_visits ASC FETCH FIRST 1 ROWS ONLY) LOOP
      v := v || 'ANSWER FACT: the QUIETEST month nationally (lowest visits) is month '
             || r.stat_month || ' with ' || r.total_visits || ' visits.' || CHR(10);
    END LOOP;
    FOR r IN (SELECT stat_year, total_visits FROM v_ai_national_yearly
               ORDER BY total_visits DESC FETCH FIRST 1 ROWS ONLY) LOOP
      v := v || 'ANSWER FACT: the BEST year nationally (highest visits) is ' || r.stat_year
             || ' with ' || r.total_visits || ' visits.' || CHR(10);
    END LOOP;
    FOR r IN (SELECT stat_year, total_visits FROM v_ai_national_yearly
               ORDER BY total_visits ASC FETCH FIRST 1 ROWS ONLY) LOOP
      v := v || 'ANSWER FACT: the WORST year nationally (lowest visits) is ' || r.stat_year
             || ' with ' || r.total_visits || ' visits.' || CHR(10);
    END LOOP;

    v := v || 'NATIONAL VISITS BY MONTH (month number, visits):' || CHR(10);
    FOR r IN (SELECT stat_month, total_visits FROM v_ai_national_monthly ORDER BY stat_month) LOOP
      v := v || r.stat_month || ', ' || r.total_visits || CHR(10);
    END LOOP;

    v := v || 'NATIONAL VISITS BY YEAR (year, visits):' || CHR(10);
    FOR r IN (SELECT stat_year, total_visits FROM v_ai_national_yearly ORDER BY stat_year) LOOP
      v := v || r.stat_year || ', ' || r.total_visits || CHR(10);
    END LOOP;

    -- if the question names a park code, add that park's details (max 2 parks)
    LOOP
      v_tok := REGEXP_SUBSTR(v_str, '[A-Z]+', 1, i);
      EXIT WHEN v_tok IS NULL OR v_nump >= 2;
      i := i + 1;
      IF LENGTH(v_tok) = 4 AND INSTR(v_done, ',' || v_tok || ',') = 0 THEN
        SELECT COUNT(*) INTO v_cnt FROM v_ai_yearly WHERE park_code = v_tok;
        IF v_cnt > 0 THEN
          v_done := v_done || v_tok || ',';
          v_nump := v_nump + 1;
          v := v || 'PARK ' || v_tok || ' VISITS BY YEAR (year, visits, growth percent vs previous year):' || CHR(10);
          FOR r IN (SELECT stat_year, total_visits, yoy_pct FROM v_ai_yearly
                     WHERE park_code = v_tok ORDER BY stat_year) LOOP
            v := v || r.stat_year || ', ' || r.total_visits || ', ' || NVL(TO_CHAR(r.yoy_pct), 'n/a') || CHR(10);
          END LOOP;
          v := v || 'PARK ' || v_tok || ' MONTH SEASONS (month, PEAK/SHOULDER/LOW):' || CHR(10);
          FOR r IN (SELECT stat_month, season FROM v_ai_seasons
                     WHERE park_code = v_tok ORDER BY stat_month) LOOP
            v := v || r.stat_month || ', ' || r.season || CHR(10);
          END LOOP;
          FOR r IN (SELECT monthly_limit, months_over_limit, months_total FROM v_ai_overcrowding
                     WHERE park_code = v_tok) LOOP
            v := v || 'PARK ' || v_tok || ' LIMIT ' || r.monthly_limit || ', months over limit '
                   || r.months_over_limit || ' of ' || r.months_total || CHR(10);
          END LOOP;
        END IF;
      END IF;
    END LOOP;
    RETURN v;
  END build_context;

  PROCEDURE ask(p_user_id NUMBER, p_question VARCHAR2) IS
    v_prompt VARCHAR2(30000);
    v_body   VARCHAR2(32000);
    v_resp   CLOB;
    v_answer VARCHAR2(4000);
    buf      VARCHAR2(32000);
    req      UTL_HTTP.REQ;
    resp     UTL_HTTP.RESP;
    p        NUMBER := 1;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_ALERTS');   -- any active user may ask
    IF p_question IS NULL OR LENGTH(TRIM(p_question)) < 3 THEN
      RAISE_APPLICATION_ERROR(-20007, 'Please type a question.');
    END IF;

    v_prompt := 'You answer questions about visits to US national park units. '
      || 'Use ONLY the DATA below. Do not use any other knowledge and never guess. '
      || 'If a line starting with ANSWER FACT answers the question, use that line. '
      || 'If the answer is not in the DATA, reply exactly: I do not have that information in the system data. '
      || 'Refer to parks by their code only. Answer in one or two short sentences.'
      || CHR(10) || 'DATA:' || CHR(10) || build_context(p_question)
      || CHR(10) || 'QUESTION: ' || p_question;

    v_body := '{"model":"' || c_model || '","prompt":"' || esc(v_prompt)
              || '","stream":false,"options":{"temperature":0}}';

    UTL_HTTP.SET_TRANSFER_TIMEOUT(600);
    req := UTL_HTTP.BEGIN_REQUEST(c_url, 'POST', 'HTTP/1.1');
    UTL_HTTP.SET_HEADER(req, 'Content-Type', 'application/json');
    UTL_HTTP.SET_HEADER(req, 'Transfer-Encoding', 'chunked');
    UTL_HTTP.WRITE_TEXT(req, v_body);
    resp := UTL_HTTP.GET_RESPONSE(req);
    BEGIN
      LOOP
        UTL_HTTP.READ_TEXT(resp, buf, 30000);
        v_resp := v_resp || buf;
      END LOOP;
    EXCEPTION
      WHEN UTL_HTTP.END_OF_BODY THEN NULL;
    END;
    UTL_HTTP.END_RESPONSE(resp);

    SELECT JSON_VALUE(v_resp, '$.response' RETURNING VARCHAR2(4000)) INTO v_answer FROM dual;
    IF v_answer IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008, 'The model returned no answer.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Question: ' || p_question);
    DBMS_OUTPUT.PUT_LINE('Answer:');
    WHILE p <= LENGTH(v_answer) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || SUBSTR(v_answer, p, 200));
      p := p + 200;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = -24247 THEN
        RAISE_APPLICATION_ERROR(-20009, 'Oracle is not allowed to call Ollama. Run the network permission step as SYSTEM.');
      ELSIF SQLCODE IN (-29273, -12541) THEN
        RAISE_APPLICATION_ERROR(-20010, 'Could not reach Ollama. Check that it is running at localhost:11434.');
      ELSE
        RAISE;
      END IF;
  END ask;
END pkg_ask;
/