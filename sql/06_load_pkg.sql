-- =============================================================================
-- 06_load_pkg.sql   (run as CCRS)
-- CCRS_LOAD : moves the raw CFPB rows into clean tables.
--
--  1. EXT_COMPLAINTS (whole 770k-row file)  --ORA_HASH sample-->  STG_COMPLAINTS
--  2. cursor over STG_COMPLAINTS, BULK COLLECT ... LIMIT 1000
--  3. every row is checked and cleaned in PL/SQL:
--        good rows  -> collections -> FORALL insert into COMPLAINTS (SAVE EXCEPTIONS)
--        bad rows   -> collections -> FORALL insert into LOAD_REJECTS (with reason)
--  4. every data problem is counted in LOAD_ISSUE_LOG with the decision taken
--  5. print_report shows what was loaded and rejected
-- =============================================================================

create or replace package ccrs_load as
  -- cleaning helpers (public so they can be tested on their own)
  function clean_text(p varchar2) return varchar2;
  function parse_date(p varchar2) return date;
  function clean_zip3(p varchar2) return varchar2;
  function yes_no(p varchar2) return varchar2;
  function clean_narrative(p clob) return clob;

  -- ADMIN only. p_bucket overrides setting SAMPLE_BUCKET (bigger = smaller sample).
  procedure run_load(p_bucket number default null);
  procedure print_report(p_run_id number default null);
end ccrs_load;
/

create or replace package body ccrs_load as

  c_min_date constant date := date '2011-12-01';   -- CFPB started 1 Dec 2011

  -- ---------------------------------------------------------- caches -------
  type t_id_map is table of number index by varchar2(400);
  g_products  t_id_map;  g_issues  t_id_map;  g_companies t_id_map;
  g_responses t_id_map;  g_channels t_id_map; g_subprod  t_id_map;
  g_subiss    t_id_map;  g_prodiss t_id_map;  g_states   t_id_map;
  type t_text_map is table of varchar2(250) index by varchar2(400);
  g_prod_map  t_text_map; g_issue_map t_text_map; g_company_names t_text_map;
  type t_seen is table of pls_integer index by pls_integer;
  g_seen t_seen;                                  -- complaint ids already loaded
  type t_counts is table of pls_integer index by varchar2(30);
  g_issue_count t_counts;

  procedure count_issue(p_code varchar2) is
  begin
    if g_issue_count.exists(p_code) then g_issue_count(p_code) := g_issue_count(p_code) + 1;
    else g_issue_count(p_code) := 1; end if;
  end;

  -- ---------------------------------------------------------- helpers ------
  function clean_text(p varchar2) return varchar2 is
  begin
    return trim(regexp_replace(translate(p, chr(9) || chr(10) || chr(13), '   '), ' {2,}', ' '));
  end;

  function parse_date(p varchar2) return date is
    l_txt varchar2(30) := trim(p);
    l_d   date;
  begin
    if l_txt is null then return null; end if;
    l_d := to_date(l_txt default null on conversion error, 'FXMM/DD/YYYY');
    if l_d is null then l_d := to_date(l_txt default null on conversion error, 'FXYYYY-MM-DD'); end if;
    if l_d is null then l_d := to_date(substr(l_txt, 1, 10) default null on conversion error, 'FXYYYY-MM-DD'); end if;
    return l_d;
  end;

  -- ZIP as found in the file -> first 3 digits (ZIP3), or null when unusable
  --   '12345' -> '123'   '088XX' -> '088' (masked by CFPB)   '12345-6789' -> '123'
  --   '2138'  -> '021'   (leading zero lost: New England ZIPs start with 0)
  --   '[0211X'-> '021'   (stray character removed)
  function clean_zip3(p varchar2) return varchar2 is
    l_txt varchar2(30) := regexp_substr(upper(trim(p)), '^[^-]*');   -- part before '-'
  begin
    l_txt := regexp_replace(l_txt, '[^0-9X]', '');
    if regexp_like(l_txt, '^[0-9]{3}[0-9X]?$') and length(l_txt) = 4 then
      l_txt := '0' || l_txt;
    end if;
    if regexp_like(l_txt, '^[0-9]{3}([0-9X]{2})?$') then
      return substr(l_txt, 1, 3);
    end if;
    return null;
  end;

  -- one key per company: "V.I.P. MORTGAGE, INC." and "VIP Mortgage Inc." are the same
  function company_key(p varchar2) return varchar2 is
  begin
    return regexp_replace(upper(p), '[^A-Z0-9]', '');
  end;

  function yes_no(p varchar2) return varchar2 is
  begin
    return case upper(trim(p)) when 'YES' then 'Y' when 'NO' then 'N' end;
  end;

  -- CFPB hides personal details as XXXX; make that readable
  function clean_narrative(p clob) return clob is
    l clob;
  begin
    if p is null or dbms_lob.getlength(p) = 0 then return null; end if;
    l := regexp_replace(p, 'XX/XX/(XXXX|[0-9]{2,4})', '[date]');
    l := regexp_replace(l, '\{\$([0-9.,]+)\}', '$\1');
    l := regexp_replace(l, 'X{2,}', '[redacted]');
    return l;
  end;

  function canonical(p_type varchar2, p_name varchar2) return varchar2 is
  begin
    if p_type = 'PRODUCT' and g_prod_map.exists(upper(p_name)) then
      count_issue('CATEGORY_RENAMED'); return g_prod_map(upper(p_name));
    elsif p_type = 'ISSUE' and g_issue_map.exists(upper(p_name)) then
      count_issue('CATEGORY_RENAMED'); return g_issue_map(upper(p_name));
    end if;
    return p_name;
  end;

  -- get-or-create helpers; keys are UPPER so "Credit Card" and "credit card" are one
  function product_id(p_name varchar2) return number is
    k varchar2(400) := upper(p_name); l_id number;
  begin
    if not g_products.exists(k) then
      insert into products (product_name) values (p_name) returning product_id into l_id;
      g_products(k) := l_id;
    end if;
    return g_products(k);
  end;

  function issue_id(p_name varchar2, p_product_id number) return number is
    k varchar2(400) := upper(p_name); l_id number;
  begin
    if not g_issues.exists(k) then
      insert into issues (issue_name) values (p_name) returning issue_id into l_id;
      g_issues(k) := l_id;
    end if;
    if not g_prodiss.exists(p_product_id || '/' || g_issues(k)) then
      insert into product_issues (product_id, issue_id) values (p_product_id, g_issues(k));
      g_prodiss(p_product_id || '/' || g_issues(k)) := 1;
    end if;
    return g_issues(k);
  end;

  function company_id(p_name varchar2) return number is
    k varchar2(400) := company_key(p_name); l_id number;
  begin
    if not g_companies.exists(k) then
      insert into companies (company_name) values (p_name) returning company_id into l_id;
      g_companies(k) := l_id;
      g_company_names(k) := p_name;
    elsif g_company_names(k) <> p_name then
      count_issue('COMPANY_NAME_VARIANT');           -- same company, other spelling
    end if;
    return g_companies(k);
  end;

  function response_id(p_text varchar2) return number is
    k varchar2(400) := upper(p_text); l_id number;
  begin
    if not g_responses.exists(k) then
      insert into company_responses (response_text, closes_case)
      values (p_text, case when upper(p_text) like 'IN PROGRESS%' then 'N' else 'Y' end)
      returning response_id into l_id;
      g_responses(k) := l_id;
    end if;
    return g_responses(k);
  end;

  function channel_id(p_name varchar2) return number is
    k varchar2(400) := upper(p_name); l_id number;
  begin
    if p_name is null then return null; end if;
    if not g_channels.exists(k) then
      insert into channels (channel_name) values (p_name) returning channel_id into l_id;
      g_channels(k) := l_id;
    end if;
    return g_channels(k);
  end;

  function sub_product_id(p_product_id number, p_name varchar2) return number is
    k varchar2(400) := p_product_id || '/' || upper(p_name); l_id number;
  begin
    if p_name is null then return null; end if;
    if not g_subprod.exists(k) then
      insert into sub_products (product_id, sub_product_name) values (p_product_id, p_name)
      returning sub_product_id into l_id;
      g_subprod(k) := l_id;
    end if;
    return g_subprod(k);
  end;

  function sub_issue_id(p_issue_id number, p_name varchar2) return number is
    k varchar2(400) := p_issue_id || '/' || upper(p_name); l_id number;
  begin
    if p_name is null then return null; end if;
    if not g_subiss.exists(k) then
      insert into sub_issues (issue_id, sub_issue_name) values (p_issue_id, p_name)
      returning sub_issue_id into l_id;
      g_subiss(k) := l_id;
    end if;
    return g_subiss(k);
  end;

  procedure load_caches is
  begin
    g_products.delete; g_issues.delete; g_companies.delete; g_responses.delete;
    g_channels.delete; g_subprod.delete; g_subiss.delete; g_prodiss.delete;
    g_states.delete; g_prod_map.delete; g_issue_map.delete; g_seen.delete; g_issue_count.delete;
    g_company_names.delete;
    for r in (select product_id, product_name from products)   loop g_products(upper(r.product_name)) := r.product_id; end loop;
    for r in (select issue_id, issue_name from issues)           loop g_issues(upper(r.issue_name)) := r.issue_id; end loop;
    for r in (select company_id, company_name from companies) loop
      g_companies(company_key(r.company_name)) := r.company_id;
      g_company_names(company_key(r.company_name)) := r.company_name;
    end loop;
    for r in (select response_id, response_text from company_responses) loop g_responses(upper(r.response_text)) := r.response_id; end loop;
    for r in (select channel_id, channel_name from channels)     loop g_channels(upper(r.channel_name)) := r.channel_id; end loop;
    for r in (select sub_product_id, product_id, sub_product_name from sub_products) loop
      g_subprod(r.product_id || '/' || upper(r.sub_product_name)) := r.sub_product_id; end loop;
    for r in (select sub_issue_id, issue_id, sub_issue_name from sub_issues) loop
      g_subiss(r.issue_id || '/' || upper(r.sub_issue_name)) := r.sub_issue_id; end loop;
    for r in (select product_id, issue_id from product_issues)   loop g_prodiss(r.product_id || '/' || r.issue_id) := 1; end loop;
    for r in (select state_code from states)                     loop g_states(r.state_code) := 1; end loop;
    for r in (select category_type, raw_value, canonical_name from category_map) loop
      if r.category_type = 'PRODUCT' then g_prod_map(upper(r.raw_value)) := r.canonical_name;
      else g_issue_map(upper(r.raw_value)) := r.canonical_name; end if;
    end loop;
    for r in (select cfpb_id from complaints where cfpb_id is not null) loop g_seen(r.cfpb_id) := 1; end loop;
  end load_caches;

  -- ---------------------------------------------------------- the load -----
  procedure run_load(p_bucket number default null) is
    l_run    load_runs.run_id%type;
    l_bucket number;

    cursor c_stg(p_run number) is
      select * from stg_complaints where run_id = p_run order by stg_id;
    type t_stg is table of c_stg%rowtype;
    l_rows t_stg;

    -- good rows: one collection per column, for FORALL
    type t_num  is table of number         index by pls_integer;
    type t_date is table of date           index by pls_integer;
    type t_vc   is table of varchar2(1000) index by pls_integer;
    type t_clob is table of clob           index by pls_integer;
    g_stg t_num; g_cfpb t_num; g_prod t_num; g_sprod t_num; g_iss t_num; g_siss t_num;
    g_comp t_num; g_chan t_num; g_resp t_num; g_state t_vc; g_zip t_vc; g_narr t_clob;
    g_recv t_date; g_sent t_date; g_status t_vc; g_timely t_vc; g_disp t_vc; g_closed t_date;

    -- rejected rows
    r_stg t_num; r_code t_vc; r_text t_vc; r_id t_vc; r_recv t_vc; r_sent t_vc;
    r_prod t_vc; r_iss t_vc; r_comp t_vc; r_resp t_vc;

    l_loaded   pls_integer := 0;
    l_rejected pls_integer := 0;
    l_staged   pls_integer;
    l_in_file  pls_integer;

    e_bulk_errors exception;
    pragma exception_init(e_bulk_errors, -24381);

    procedure reject(i pls_integer, p_code varchar2, p_text varchar2) is
      n pls_integer := r_stg.count + 1;
    begin
      r_stg(n)  := l_rows(i).stg_id;
      r_code(n) := p_code;
      r_text(n) := p_text;
      r_id(n)   := substr(l_rows(i).complaint_id, 1, 30);
      r_recv(n) := substr(l_rows(i).date_received, 1, 30);
      r_sent(n) := substr(l_rows(i).date_sent, 1, 30);
      r_prod(n) := substr(l_rows(i).product, 1, 400);
      r_iss(n)  := substr(l_rows(i).issue, 1, 400);
      r_comp(n) := substr(l_rows(i).company, 1, 400);
      r_resp(n) := substr(l_rows(i).company_response, 1, 200);
      count_issue(p_code);
    end;

    procedure process_row(i pls_integer) is
      l_id      number;
      l_recv    date;
      l_sent    date;
      l_product varchar2(400);
      l_issue   varchar2(400);
      l_company varchar2(400);
      l_resp    varchar2(400);
      l_state   varchar2(30);
      l_zip_raw varchar2(30);
      n         pls_integer;
      l_prod_id number;
      l_iss_id  number;
      l_resp_id number;
      l_closes  char(1);
    begin
      -- 1. complaint id must be a whole number, and only once
      -- note: NOT REGEXP_LIKE(NULL, ...) is NULL, not TRUE, so test NULL explicitly
      if trim(l_rows(i).complaint_id) is null
         or not regexp_like(trim(l_rows(i).complaint_id), '^[0-9]{1,15}$') then
        reject(i, 'BAD_ID', 'Complaint ID is missing or not a number: "' || substr(l_rows(i).complaint_id, 1, 40) || '"');
        return;
      end if;
      l_id := to_number(trim(l_rows(i).complaint_id));
      if g_seen.exists(l_id) then
        reject(i, 'DUPLICATE_ID', 'Complaint ID ' || l_id || ' appears more than once; first copy kept');
        return;
      end if;

      -- 2. dates
      l_recv := parse_date(l_rows(i).date_received);
      if l_recv is null then
        reject(i, 'BAD_DATE_RECEIVED', 'Date received is missing or not a date: "' || l_rows(i).date_received || '"');
        return;
      end if;
      if l_recv < c_min_date or l_recv > sysdate then
        reject(i, 'DATE_OUT_OF_RANGE', 'Date received ' || to_char(l_recv, 'YYYY-MM-DD') ||
               ' is outside the CFPB period (Dec 2011 to today)');
        return;
      end if;
      l_sent := parse_date(l_rows(i).date_sent);
      if l_sent is null and trim(l_rows(i).date_sent) is not null then
        count_issue('BAD_DATE_SENT');                 -- keep complaint, forget the bad date
      end if;
      -- 7,053 rows of the file (2011-2014 only) are sent exactly 1 day before they
      -- were received: a systematic recording shift, not a broken row -> fix it.
      if l_sent = l_recv - 1 then
        count_issue('SENT_1_DAY_EARLY');
        l_sent := l_recv;
      end if;
      if l_sent < l_recv then
        reject(i, 'SENT_BEFORE_RECEIVED', 'Sent to company (' || to_char(l_sent, 'YYYY-MM-DD') ||
               ') before it was received (' || to_char(l_recv, 'YYYY-MM-DD') || ')');
        return;
      end if;
      if l_sent - l_recv > 60 then
        count_issue('SLOW_FORWARDING');               -- outlier, kept
      end if;

      -- 3. required categories
      l_product := clean_text(l_rows(i).product);
      l_issue   := clean_text(l_rows(i).issue);
      l_company := clean_text(l_rows(i).company);
      l_resp    := clean_text(l_rows(i).company_response);
      if l_product is null then reject(i, 'MISSING_PRODUCT', 'Product is empty');            return; end if;
      if l_issue   is null then reject(i, 'MISSING_ISSUE',   'Issue is empty');              return; end if;
      if l_company is null then reject(i, 'MISSING_COMPANY', 'Company is empty');            return; end if;
      if l_resp    is null then reject(i, 'MISSING_RESPONSE','Company response is empty');   return; end if;
      if l_product <> l_rows(i).product or l_issue <> l_rows(i).issue or l_company <> l_rows(i).company then
        count_issue('EXTRA_SPACES');
      end if;
      l_product := canonical('PRODUCT', l_product);
      l_issue   := canonical('ISSUE',   l_issue);

      -- 4. optional fields: fix what we can, otherwise null
      l_state := upper(trim(l_rows(i).state));
      if l_state is null then
        count_issue('MISSING_STATE');
      elsif not g_states.exists(l_state) then
        count_issue('UNKNOWN_STATE'); l_state := null;
      end if;

      l_zip_raw := upper(trim(l_rows(i).zip_code));
      if l_zip_raw is null then
        count_issue('MISSING_ZIP');
      elsif clean_zip3(l_zip_raw) is null then
        count_issue('INVALID_ZIP');
      else
        if regexp_like(l_zip_raw, '[^0-9X-]') then count_issue('ZIP_STRAY_CHAR'); end if;
        if length(regexp_replace(regexp_substr(l_zip_raw, '^[^-]*'), '[^0-9X]', '')) = 4 then
          count_issue('ZIP_LEADING_ZERO');
        end if;
        if instr(l_zip_raw, 'X') > 0 then count_issue('MASKED_ZIP'); end if;
      end if;

      if l_rows(i).narrative is null or dbms_lob.getlength(l_rows(i).narrative) = 0 then
        count_issue('NO_NARRATIVE');
      elsif dbms_lob.instr(l_rows(i).narrative, 'XX') > 0 then
        count_issue('MASKED_NARRATIVE');
      end if;
      if yes_no(l_rows(i).timely_response) is null then count_issue('MISSING_TIMELY'); end if;

      -- 5. good row: look up / create reference ids and queue it
      l_prod_id := product_id(l_product);
      l_iss_id  := issue_id(l_issue, l_prod_id);
      l_resp_id := response_id(l_resp);
      select closes_case into l_closes from company_responses where response_id = l_resp_id;

      n := g_stg.count + 1;
      g_stg(n)    := l_rows(i).stg_id;
      g_cfpb(n)   := l_id;
      g_prod(n)   := l_prod_id;
      g_sprod(n)  := sub_product_id(l_prod_id, clean_text(l_rows(i).sub_product));
      g_iss(n)    := l_iss_id;
      g_siss(n)   := sub_issue_id(l_iss_id, clean_text(l_rows(i).sub_issue));
      g_comp(n)   := company_id(l_company);
      g_chan(n)   := channel_id(clean_text(l_rows(i).submitted_via));
      g_resp(n)   := l_resp_id;
      g_state(n)  := l_state;
      g_zip(n)    := clean_zip3(l_zip_raw);
      g_narr(n)   := clean_narrative(l_rows(i).narrative);
      g_recv(n)   := l_recv;
      g_sent(n)   := l_sent;
      g_status(n) := case l_closes when 'Y' then 'CLOSED' else 'IN_PROGRESS' end;
      g_closed(n) := case l_closes when 'Y' then nvl(l_sent, l_recv) end;
      g_timely(n) := yes_no(l_rows(i).timely_response);
      g_disp(n)   := yes_no(l_rows(i).consumer_disputed);
      g_seen(l_id) := 1;
    end process_row;

    procedure flush is
      l_err_idx pls_integer;
    begin
      if g_stg.count > 0 then
        begin
          forall i in indices of g_stg save exceptions
            insert into complaints (cfpb_id, source, product_id, sub_product_id, issue_id, sub_issue_id,
                                    company_id, channel_id, state_code, zip3, narrative, date_received,
                                    date_sent, status, response_id, response_date, timely, disputed, closed_at)
            values (g_cfpb(i), 'HISTORICAL', g_prod(i), g_sprod(i), g_iss(i), g_siss(i),
                    g_comp(i), g_chan(i), g_state(i), g_zip(i), g_narr(i), g_recv(i),
                    g_sent(i), g_status(i), g_resp(i), g_sent(i), g_timely(i), g_disp(i), g_closed(i));
          l_loaded := l_loaded + g_stg.count;
        exception
          when e_bulk_errors then
            -- rows the database itself refused: keep them as rejects too
            l_loaded := l_loaded + g_stg.count - sql%bulk_exceptions.count;
            for e in 1 .. sql%bulk_exceptions.count loop
              l_err_idx := sql%bulk_exceptions(e).error_index;
              declare n pls_integer := r_stg.count + 1; begin
                r_stg(n)  := g_stg(l_err_idx);
                r_code(n) := 'DB_CONSTRAINT';
                r_text(n) := substr('Database refused the row: ' || sqlerrm(-sql%bulk_exceptions(e).error_code), 1, 400);
                r_id(n)   := g_cfpb(l_err_idx);
                r_recv(n) := to_char(g_recv(l_err_idx), 'YYYY-MM-DD');
                r_sent(n) := to_char(g_sent(l_err_idx), 'YYYY-MM-DD');
                r_prod(n) := null; r_iss(n) := null; r_comp(n) := null; r_resp(n) := null;
                count_issue('DB_CONSTRAINT');
              end;
            end loop;
        end;
      end if;

      if r_stg.count > 0 then
        forall i in indices of r_stg
          insert into load_rejects (run_id, stg_id, reason_code, reason_text, raw_complaint_id,
                                    raw_date_received, raw_date_sent, raw_product, raw_issue,
                                    raw_company, raw_response)
          values (l_run, r_stg(i), r_code(i), r_text(i), r_id(i), r_recv(i), r_sent(i),
                  r_prod(i), r_iss(i), r_comp(i), r_resp(i));
        l_rejected := l_rejected + r_stg.count;
      end if;

      g_stg.delete; g_cfpb.delete; g_prod.delete; g_sprod.delete; g_iss.delete; g_siss.delete;
      g_comp.delete; g_chan.delete; g_resp.delete; g_state.delete; g_zip.delete; g_narr.delete;
      g_recv.delete; g_sent.delete; g_status.delete; g_timely.delete; g_disp.delete; g_closed.delete;
      r_stg.delete; r_code.delete; r_text.delete; r_id.delete; r_recv.delete; r_sent.delete;
      r_prod.delete; r_iss.delete; r_comp.delete; r_resp.delete;
    end flush;

    procedure log_issue(p_code varchar2, p_action varchar2, p_decision varchar2) is
    begin
      if g_issue_count.exists(p_code) then
        insert into load_issue_log (run_id, issue_code, rows_affected, action_taken, decision)
        values (l_run, p_code, g_issue_count(p_code), p_action, p_decision);
      end if;
    end;
  begin
    ccrs_sec.require_role('ADMIN');
    l_bucket := nvl(p_bucket, ccrs_sec.setting('SAMPLE_BUCKET'));
    if l_bucket < 0 or l_bucket != trunc(l_bucket) then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Sample bucket must be a whole number >= 0 (0 = load every row).');
    end if;

    insert into load_runs (run_by, sample_bucket) values (ccrs_sec.current_username, l_bucket)
    returning run_id into l_run;
    commit;

    ccrs_sec.api_on;
    load_caches;

    -- step 1: raw file -> staging (sample by hash of the id, so it is spread over all
    -- years and the same rows come back every time). Rows without a usable id are
    -- also staged so that they show up as rejects instead of disappearing.
    select count(*) into l_in_file from ext_complaints;
    insert into stg_complaints (run_id, date_received, product, sub_product, issue, sub_issue,
                                narrative, company, state, zip_code, submitted_via, date_sent,
                                company_response, timely_response, consumer_disputed, complaint_id)
    select l_run, date_received, product, sub_product, issue, sub_issue, narrative, company,
           state, zip_code, submitted_via, date_sent, company_response, timely_response,
           consumer_disputed, complaint_id
      from ext_complaints
     where l_bucket = 0
        or ora_hash(trim(complaint_id), l_bucket) = 0
        or not regexp_like(trim(complaint_id), '^[0-9]{1,15}$')
        or complaint_id is null;
    l_staged := sql%rowcount;

    -- steps 2-3: clean in batches of 1000
    open c_stg(l_run);
    loop
      fetch c_stg bulk collect into l_rows limit 1000;
      exit when l_rows.count = 0;
      for i in 1 .. l_rows.count loop
        process_row(i);
      end loop;
      flush;
    end loop;
    close c_stg;

    -- step 4: what we found and what we decided
    log_issue('BAD_ID',             'REJECTED', 'No usable complaint ID: the row cannot be traced, so it is rejected.');
    log_issue('DUPLICATE_ID',       'REJECTED', 'Same complaint ID twice: the first copy is kept, later copies are rejected.');
    log_issue('BAD_DATE_RECEIVED',  'REJECTED', 'Date received is needed for monthly counts, due dates and the forecast.');
    log_issue('DATE_OUT_OF_RANGE',  'REJECTED', 'A date before the CFPB opened (Dec 2011) or in the future is an error.');
    log_issue('SENT_BEFORE_RECEIVED','REJECTED','Sent to the company 2+ days before it was received: the dates are wrong.');
    log_issue('MISSING_PRODUCT',    'REJECTED', 'Rule 1: a complaint must have a valid product.');
    log_issue('MISSING_ISSUE',      'REJECTED', 'Rule 1: a complaint must have a valid issue.');
    log_issue('MISSING_COMPANY',    'REJECTED', 'Questions about companies need the company name.');
    log_issue('MISSING_RESPONSE',   'REJECTED', 'A historical case without a company response cannot be analysed for late answers.');
    log_issue('DB_CONSTRAINT',      'REJECTED', 'Refused by a table constraint; message kept in LOAD_REJECTS.');
    log_issue('CATEGORY_RENAMED',   'FIXED',    'April 2017 CFPB product/issue names mapped to the older names (CATEGORY_MAP) so trends stay continuous.');
    log_issue('EXTRA_SPACES',       'FIXED',    'Leading/trailing/double spaces and line breaks removed from names.');
    log_issue('SENT_1_DAY_EARLY',   'FIXED',    'Sent exactly 1 day before received (only 2011-2014, a recording shift): date sent set to date received.');
    log_issue('COMPANY_NAME_VARIANT','FIXED',   'Same company spelled differently (case/punctuation): merged into one company.');
    log_issue('ZIP_LEADING_ZERO',   'FIXED',    'ZIP with 4 digits lost its leading 0 (e.g. 2138 = 02138): 0 added back.');
    log_issue('ZIP_STRAY_CHAR',     'FIXED',    'Stray character in ZIP (e.g. [0211X): removed.');
    log_issue('MASKED_ZIP',         'FIXED',    'ZIP masked by CFPB (e.g. 088XX): first 3 digits kept as ZIP3.');
    log_issue('MASKED_NARRATIVE',   'FIXED',    'XXXX masks in the narrative replaced by [redacted] / [date] so text is readable.');
    log_issue('BAD_DATE_SENT',      'SET_NULL', 'Unreadable "date sent to company" set to null; the complaint is still useful.');
    log_issue('INVALID_ZIP',        'SET_NULL', 'ZIP that is not a US ZIP set to null.');
    log_issue('UNKNOWN_STATE',      'SET_NULL', 'State code not in STATES set to null; complaint kept.');
    log_issue('MISSING_STATE',      'KEPT',     'No state given; complaint kept, state is optional.');
    log_issue('MISSING_ZIP',        'KEPT',     'No ZIP given; complaint kept, ZIP is optional.');
    log_issue('NO_NARRATIVE',       'KEPT',     'Narratives exist only when the consumer agreed to publish (from 2015); kept without text.');
    log_issue('MISSING_TIMELY',     'SET_NULL', '"Timely response?" missing or not Yes/No: stored as unknown.');
    log_issue('SLOW_FORWARDING',    'KEPT',     'Outlier: sent to company more than 60 days after receipt. Real but rare; kept and counted.');

    update load_runs
       set finished_at = systimestamp, rows_in_file = l_in_file, rows_staged = l_staged,
           rows_loaded = l_loaded, rows_rejected = l_rejected, status = 'DONE'
     where run_id = l_run;
    ccrs_sec.api_off;
    commit;
    print_report(l_run);
  exception
    when others then
      ccrs_sec.api_off;
      if c_stg%isopen then close c_stg; end if;
      rollback;
      if l_run is not null then
        update load_runs set status = 'FAILED', finished_at = systimestamp where run_id = l_run;
        commit;
      end if;
      raise;
  end run_load;

  -- ---------------------------------------------------------- report -------
  procedure print_report(p_run_id number default null) is
    l_run load_runs%rowtype;
    procedure p(s varchar2) is begin dbms_output.put_line(s); end;
  begin
    select * into l_run from load_runs
     where run_id = nvl(p_run_id, (select max(run_id) from load_runs));
    p(rpad('=', 78, '='));
    p(' DATA LOAD REPORT  -  run ' || l_run.run_id || ' by ' || l_run.run_by || '  (' || l_run.status || ')');
    p(rpad('=', 78, '='));
    p(rpad(' Rows in file', 40)       || lpad(to_char(l_run.rows_in_file, '999,999,990'), 14));
    p(rpad(' Rows sampled into staging', 40) || lpad(to_char(l_run.rows_staged, '999,999,990'), 14) ||
      '   (ORA_HASH bucket ' || l_run.sample_bucket || ')');
    p(rpad(' Rows loaded into COMPLAINTS', 40) || lpad(to_char(l_run.rows_loaded, '999,999,990'), 14));
    p(rpad(' Rows rejected (kept in LOAD_REJECTS)', 40) || lpad(to_char(l_run.rows_rejected, '999,999,990'), 14));
    p(rpad('-', 78, '-'));
    p(' ' || rpad('Problem', 22) || rpad('Action', 10) || lpad('Rows', 8) || '  Decision');
    p(rpad('-', 78, '-'));
    for r in (select * from load_issue_log where run_id = l_run.run_id
               order by decode(action_taken, 'REJECTED', 1, 'FIXED', 2, 'SET_NULL', 3, 4), rows_affected desc) loop
      p(' ' || rpad(r.issue_code, 22) || rpad(r.action_taken, 10) || lpad(r.rows_affected, 8) || '  ' ||
        substr(r.decision, 1, 120));
    end loop;
    p(rpad('=', 78, '='));
  exception
    when no_data_found then
      p('No load run found.');
  end print_report;

end ccrs_load;
/
