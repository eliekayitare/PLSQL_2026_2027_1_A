-- =============================================================================
-- 11_ai_ask_pkg.sql   (run as CCRS_AI - the read-only AI schema)
-- CCRS_ASK : "Ask your system" - a question in normal words, answered by a
-- free local Ollama model (http://localhost:11434) using ONLY the CCRS.V_AI_* views.
--
-- How it stays safe and honest
--  * CCRS_AI owns no tables and was granted only SELECT on CCRS.V_AI_* views.
--    Even a bad query cannot change data: the account has no right to.
--  * The SQL the model writes is checked: one SELECT/WITH, no ; no DML/DDL/PLSQL
--    words, and every FROM/JOIN must be a V_AI_ view. Max 50 rows.
--  * The model then answers ONLY from the rows returned. No rows -> it says so.
--  * Question, SQL and answer are logged by CCRS_APP.ASK in CCRS.AI_QUESTIONS.
-- =============================================================================

create or replace package ccrs_ask authid definer as
  g_model    varchar2(60)  := 'qwen2.5:1.5b';   -- small free model (~1 GB): ollama pull qwen2.5:1.5b
  g_endpoint varchar2(200) := 'http://localhost:11434/api/generate';

  procedure ask(p_question in varchar2, p_sql out varchar2, p_answer out clob);
  -- exposed for testing
  function  call_ollama(p_prompt clob) return clob;
  function  is_safe_sql(p_sql varchar2, p_reason out varchar2) return boolean;
  function  run_query(p_sql varchar2, p_max_rows pls_integer default 50) return clob;
end ccrs_ask;
/

create or replace package body ccrs_ask as

  e_ai exception; pragma exception_init(e_ai, -20014);

  function catalog return clob is
    l clob;
  begin
    for v in (select table_name, listagg(column_name || ' ' || data_type, ', ')
                                   within group (order by column_id) cols
                from all_tab_columns
               where owner = 'CCRS' and table_name like 'V\_AI\_%' escape '\'
               group by table_name order by table_name) loop
      l := l || 'CCRS.' || v.table_name || '(' || v.cols || ')' || chr(10);
    end loop;
    return l;
  end;

  function call_ollama(p_prompt clob) return clob is
    l_req   utl_http.req;
    l_resp  utl_http.resp;
    l_body  json_object_t := json_object_t();
    l_opts  json_object_t := json_object_t();
    l_clob  clob;
    l_blob  blob;
    l_out   clob;
    l_buf   varchar2(32767);
    l_raw   raw(32767);
    l_off   integer := 1;
    l_len   integer;
    l_dest  integer := 1; l_src integer := 1; l_ctx integer := dbms_lob.default_lang_ctx; l_warn integer;
  begin
    l_opts.put('temperature', 0);
    l_body.put('model', g_model);
    l_body.put('prompt', p_prompt);
    l_body.put('stream', false);
    l_body.put('options', l_opts);
    l_clob := l_body.to_clob;

    dbms_lob.createtemporary(l_blob, true);
    dbms_lob.converttoblob(l_blob, l_clob, dbms_lob.lobmaxsize, l_dest, l_src,
                           nls_charset_id('AL32UTF8'), l_ctx, l_warn);
    l_len := dbms_lob.getlength(l_blob);

    utl_http.set_transfer_timeout(300);
    l_req := utl_http.begin_request(g_endpoint, 'POST', 'HTTP/1.1');
    utl_http.set_header(l_req, 'Content-Type', 'application/json; charset=utf-8');
    utl_http.set_header(l_req, 'Content-Length', l_len);
    while l_off <= l_len loop
      l_raw := dbms_lob.substr(l_blob, 16000, l_off);
      utl_http.write_raw(l_req, l_raw);
      l_off := l_off + 16000;
    end loop;
    l_resp := utl_http.get_response(l_req);
    utl_http.set_body_charset(l_resp, 'UTF-8');
    dbms_lob.createtemporary(l_out, true);
    begin
      loop
        utl_http.read_text(l_resp, l_buf, 32000);
        dbms_lob.writeappend(l_out, length(l_buf), l_buf);
      end loop;
    exception
      when utl_http.end_of_body then utl_http.end_response(l_resp);
    end;
    if l_resp.status_code <> 200 then
      raise_application_error(-20014, 'Ollama returned HTTP ' || l_resp.status_code || ': ' ||
                              dbms_lob.substr(l_out, 300, 1));
    end if;
    return json_object_t.parse(l_out).get_clob('response');
  exception
    when e_ai then raise;
    when others then
      raise_application_error(-20014,
        'Could not reach the local AI model (' || g_model || ' at ' || g_endpoint ||
        '). Is Ollama running? Detail: ' || substr(sqlerrm, 1, 300));
  end call_ollama;

  function clean_sql(p clob) return varchar2 is
    l varchar2(32767) := dbms_lob.substr(p, 4000, 1);
  begin
    l := regexp_replace(l, '```(sql)?', '', 1, 0, 'i');     -- markdown fences
    l := regexp_replace(l, '^\s*SQL:\s*', '', 1, 0, 'i');
    l := trim(both chr(10) from trim(l));
    l := regexp_replace(l, ';\s*$', '');                    -- trailing semicolon
    -- bare V_AI_ names -> CCRS.V_AI_
    l := regexp_replace(l, '(^|[^.A-Za-z0-9_"])(V_AI_)', '\1CCRS.\2', 1, 0, 'i');
    return trim(l);
  end;

  function is_safe_sql(p_sql varchar2, p_reason out varchar2) return boolean is
    u      varchar2(32767) := upper(p_sql);
    l_obj  varchar2(200);
    l_ctes varchar2(4000) := ',';
    i      pls_integer := 1;
  begin
    if not regexp_like(u, '^\s*(SELECT|WITH)\s') then
      p_reason := 'only SELECT queries are allowed'; return false;
    end if;
    if instr(u, ';') > 0 then
      p_reason := 'more than one statement'; return false;
    end if;
    if regexp_like(u, '(^|[^A-Z0-9_])(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|EXECUTE|BEGIN|DECLARE|CALL|COMMIT|ROLLBACK|LOCK|DBMS_[A-Z_]*|UTL_[A-Z_]*|SYS\.)([^A-Z0-9_]|$)') then
      p_reason := 'the query contains a forbidden word'; return false;
    end if;
    -- names defined in WITH ... AS (
    loop
      l_obj := regexp_substr(u, '(WITH|,)\s*([A-Z][A-Z0-9_]*)\s+AS\s*\(', 1, i, null, 2);
      exit when l_obj is null;
      l_ctes := l_ctes || l_obj || ',';
      i := i + 1;
    end loop;
    -- everything after FROM / JOIN must be a V_AI_ view, a WITH name or a sub-query
    i := 1;
    loop
      l_obj := regexp_substr(u, '(FROM|JOIN)\s+([A-Z0-9_$#."(]+)', 1, i, null, 2);
      exit when l_obj is null;
      if substr(l_obj, 1, 1) <> '('
         and not regexp_like(replace(l_obj, '"'), '^CCRS\.V_AI_[A-Z0-9_]+$')
         and instr(l_ctes, ',' || l_obj || ',') = 0 then
        p_reason := 'it reads ' || l_obj || ', which is not one of the allowed V_AI_ views';
        return false;
      end if;
      i := i + 1;
    end loop;
    return true;
  end is_safe_sql;

  function run_query(p_sql varchar2, p_max_rows pls_integer default 50) return clob is
    c      integer := dbms_sql.open_cursor;
    l_cols dbms_sql.desc_tab2;
    l_n    integer;
    l_val  varchar2(4000);
    l_out  clob;
    l_line varchar2(32767);
    l_rows pls_integer := 0;
  begin
    dbms_sql.parse(c, 'select * from (' || p_sql || ') where rownum <= ' || p_max_rows, dbms_sql.native);
    dbms_sql.describe_columns2(c, l_n, l_cols);
    for j in 1 .. l_n loop
      dbms_sql.define_column(c, j, l_val, 4000);
      l_line := l_line || case when j > 1 then ' | ' end || l_cols(j).col_name;
    end loop;
    l_out := l_line || chr(10);
    l_n := dbms_sql.execute(c);
    while dbms_sql.fetch_rows(c) > 0 loop
      l_line := null;
      for j in 1 .. l_cols.count loop
        dbms_sql.column_value(c, j, l_val);
        l_line := l_line || case when j > 1 then ' | ' end || l_val;
      end loop;
      l_out := l_out || l_line || chr(10);
      l_rows := l_rows + 1;
    end loop;
    dbms_sql.close_cursor(c);
    if l_rows = 0 then return null; end if;
    return l_out;
  exception
    when others then
      if dbms_sql.is_open(c) then dbms_sql.close_cursor(c); end if;
      raise;
  end run_query;

  procedure ask(p_question in varchar2, p_sql out varchar2, p_answer out clob) is
    l_prompt clob;
    l_sql    varchar2(32767);
    l_reason varchar2(400);
    l_rows   clob;
    l_try    pls_integer := 0;
    l_error  varchar2(1000);
  begin
    if trim(p_question) is null then
      raise_application_error(-20014, 'Please type a question.');
    end if;

    -- step 1: the model writes one SELECT over the allowed views (1 retry on error)
    loop
      l_try := l_try + 1;
      l_prompt :=
        'You write ONE Oracle SQL SELECT statement that answers the question.' || chr(10) ||
        'Rules:' || chr(10) ||
        '- Use ONLY these views (always write the CCRS. prefix):' || chr(10) || catalog ||
        '- Only SELECT. No semicolon. No explanation, no markdown: output the SQL only.' || chr(10) ||
        '- For "top" or "most" questions use ORDER BY ... DESC FETCH FIRST 10 ROWS ONLY.' || chr(10) ||
        '- Compare text with UPPER(column) LIKE UPPER(''%word%'').' || chr(10) ||
        '- month_start is a DATE (first day of the month).' || chr(10) ||
        '- If the views cannot answer the question, output exactly: NO_SQL' || chr(10) ||
        case when l_error is not null then
          'Your previous SQL was: ' || l_sql || chr(10) || 'It failed with: ' || l_error ||
          chr(10) || 'Write a corrected SQL.' || chr(10) end ||
        'Question: ' || p_question || chr(10) || 'SQL:';
      l_sql := clean_sql(call_ollama(l_prompt));

      if upper(l_sql) like '%NO_SQL%' then
        p_sql := null;
        p_answer := 'I cannot answer that from the complaint data. I can answer questions about complaint counts by ' ||
                    'product, issue, company, state, month and year, late responses, open and overdue cases, ' ||
                    'officer workload and the volume forecast.';
        return;
      end if;

      if not is_safe_sql(l_sql, l_reason) then
        l_error := 'Refused: ' || l_reason;
      else
        begin
          l_rows := run_query(l_sql);
          l_error := null;
        exception when others then
          l_error := substr(sqlerrm, 1, 500);
        end;
      end if;
      exit when l_error is null or l_try >= 2;
    end loop;

    p_sql := l_sql;
    if l_error is not null then
      p_answer := 'Sorry, I could not build a safe query for that question (' || l_error ||
                  '). Try asking it in a simpler way.';
      return;
    end if;
    if l_rows is null then
      p_answer := 'The data has no rows that match this question, so I have no answer to give.';
      return;
    end if;

    -- step 2: the model answers using only the returned rows
    l_prompt :=
      'Answer the question using ONLY the data rows below. Do not use any other knowledge.' || chr(10) ||
      'Do not invent numbers or names that are not in the rows. If the rows do not answer the question, say so.' || chr(10) ||
      'The data is a sample of US CFPB consumer complaints (Dec 2011 - 2017) plus complaints filed in this system.' || chr(10) ||
      'Answer in at most 4 short sentences, plain English.' || chr(10) ||
      'Question: ' || p_question || chr(10) ||
      'Data rows (first line = column names):' || chr(10) || l_rows || chr(10) || 'Answer:';
    p_answer := trim(call_ollama(l_prompt));
  end ask;

end ccrs_ask;
/

grant execute on ccrs_ask to ccrs;
