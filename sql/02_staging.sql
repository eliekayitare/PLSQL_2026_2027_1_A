-- =============================================================================
-- 02_staging.sql   (run as CCRS)
-- Raw data path:  CSV file -> EXT_COMPLAINTS (external table, every value text)
--                 -> STG_COMPLAINTS (sampled raw rows) -> PL/SQL cleaning
--                 -> COMPLAINTS  (good rows)  /  LOAD_REJECTS (bad rows + reason)
-- =============================================================================

-- The Kaggle file "Consumer_Complaints.csv" (CFPB, 18 columns). Every column is
-- read as text so that a bad value never stops the read: PL/SQL decides later.
-- "csv with embedded" lets narratives contain commas, quotes and line breaks.
create table ext_complaints (
  date_received     varchar2(30),
  product           varchar2(400),
  sub_product       varchar2(400),
  issue             varchar2(400),
  sub_issue         varchar2(400),
  narrative         clob,
  company_public_response varchar2(400),
  company           varchar2(400),
  state             varchar2(30),
  zip_code          varchar2(30),
  tags              varchar2(100),
  consumer_consent  varchar2(100),
  submitted_via     varchar2(100),
  date_sent         varchar2(30),
  company_response  varchar2(200),
  timely_response   varchar2(20),
  consumer_disputed varchar2(20),
  complaint_id      varchar2(30)
)
organization external (
  type oracle_loader
  default directory ccrs_data_dir
  access parameters (
    records delimited by detected newline   -- works for LF (this file) and CRLF
    characterset al32utf8
    skip 1
    badfile ccrs_data_dir:'ext_complaints.bad'
    logfile ccrs_data_dir:'ext_complaints.log'
    nodiscardfile
    fields csv with embedded terminated by ',' optionally enclosed by '"'
    missing field values are null
    (
      date_received     char(30),
      product           char(400),
      sub_product       char(400),
      issue             char(400),
      sub_issue         char(400),
      narrative         char(40000),
      company_public_response char(400),
      company           char(400),
      state             char(30),
      zip_code          char(30),
      tags              char(100),
      consumer_consent  char(100),
      submitted_via     char(100),
      date_sent         char(30),
      company_response  char(200),
      timely_response   char(20),
      consumer_disputed char(20),
      complaint_id      char(30)
    )
  )
  location ('Consumer_Complaints.csv')
)
reject limit unlimited;

create table load_runs (
  run_id        number generated always as identity constraint pk_load_runs primary key,
  started_at    timestamp default systimestamp not null,
  finished_at   timestamp,
  run_by        varchar2(40) not null,
  sample_bucket number not null,          -- keep rows where ORA_HASH(complaint id, bucket) = 0
  rows_in_file  number,
  rows_staged   number,
  rows_loaded   number,
  rows_rejected number,
  status        varchar2(10) default 'RUNNING' not null
                constraint ck_load_runs_status check (status in ('RUNNING','DONE','FAILED'))
);

-- sampled raw rows, exactly as they were in the file
create table stg_complaints (
  stg_id            number generated always as identity constraint pk_stg_complaints primary key,
  run_id            number not null constraint fk_stg_run references load_runs,
  date_received     varchar2(30),
  product           varchar2(400),
  sub_product       varchar2(400),
  issue             varchar2(400),
  sub_issue         varchar2(400),
  narrative         clob,
  company           varchar2(400),
  state             varchar2(30),
  zip_code          varchar2(30),
  submitted_via     varchar2(100),
  date_sent         varchar2(30),
  company_response  varchar2(200),
  timely_response   varchar2(20),
  consumer_disputed varchar2(20),
  complaint_id      varchar2(30)
);

-- bad rows are never lost: the raw values are kept with the reason
create table load_rejects (
  reject_id      number generated always as identity constraint pk_load_rejects primary key,
  run_id         number not null constraint fk_rej_run references load_runs,
  stg_id         number not null constraint fk_rej_stg references stg_complaints,
  reason_code    varchar2(30)  not null,
  reason_text    varchar2(400) not null,
  raw_complaint_id varchar2(30),
  raw_date_received varchar2(30),
  raw_date_sent  varchar2(30),
  raw_product    varchar2(400),
  raw_issue      varchar2(400),
  raw_company    varchar2(400),
  raw_response   varchar2(200),
  rejected_at    timestamp default systimestamp not null
);
create index ix_rej_run on load_rejects(run_id, reason_code);

-- every kind of data problem found, how many rows, and what we decided to do
create table load_issue_log (
  run_id        number not null constraint fk_issue_run references load_runs,
  issue_code    varchar2(30) not null,
  rows_affected number not null,
  action_taken  varchar2(12) not null constraint ck_issue_action check (action_taken in ('REJECTED','FIXED','SET_NULL','KEPT')),
  decision      varchar2(400) not null,
  constraint pk_load_issue_log primary key (run_id, issue_code)
);
