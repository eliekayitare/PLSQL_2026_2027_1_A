-- =============================================================================
-- 01_tables.sql   (run as CCRS)
-- Core tables of the Consumer Complaint Resolution System.
-- 18 related tables: lookups, users, complaints, history, alerts, audit,
-- settings, forecasts and AI question log.  (Staging tables are in 02.)
-- =============================================================================

-- ---------- reference data ---------------------------------------------------
create table roles (
  role_id    number(2)    constraint pk_roles primary key,
  role_name  varchar2(20) constraint nn_roles_name not null
                          constraint uq_roles_name unique
                          constraint ck_roles_name check (role_name in ('CONSUMER','OFFICER','ADMIN')),
  description varchar2(200)
);

create table states (
  state_code char(2)      constraint pk_states primary key,
  state_name varchar2(60) constraint nn_states_name not null
);

create table products (
  product_id   number generated always as identity constraint pk_products primary key,
  product_name varchar2(120) constraint nn_products_name not null
                             constraint uq_products_name unique,
  is_active    char(1) default 'Y' not null constraint ck_products_active check (is_active in ('Y','N')),
  created_at   date default sysdate not null
);

create table sub_products (
  sub_product_id   number generated always as identity constraint pk_sub_products primary key,
  product_id       number not null constraint fk_subprod_product references products,
  sub_product_name varchar2(150) not null,
  constraint uq_subprod unique (product_id, sub_product_name)
);

create table issues (
  issue_id   number generated always as identity constraint pk_issues primary key,
  issue_name varchar2(200) constraint nn_issues_name not null
                           constraint uq_issues_name unique,
  is_active  char(1) default 'Y' not null constraint ck_issues_active check (is_active in ('Y','N'))
);

-- which issues are valid for which product (business rule 1)
create table product_issues (
  product_id number not null constraint fk_pi_product references products,
  issue_id   number not null constraint fk_pi_issue   references issues,
  constraint pk_product_issues primary key (product_id, issue_id)
);

create table sub_issues (
  sub_issue_id   number generated always as identity constraint pk_sub_issues primary key,
  issue_id       number not null constraint fk_subiss_issue references issues,
  sub_issue_name varchar2(250) not null,
  constraint uq_subiss unique (issue_id, sub_issue_name)
);

create table companies (
  company_id   number generated always as identity constraint pk_companies primary key,
  company_name varchar2(200) constraint nn_companies_name not null
                             constraint uq_companies_name unique
);

create table company_responses (
  response_id   number generated always as identity constraint pk_company_responses primary key,
  response_text varchar2(80) constraint nn_resp_text not null
                             constraint uq_resp_text unique,
  closes_case   char(1) default 'Y' not null constraint ck_resp_closes check (closes_case in ('Y','N'))
);

create table channels (
  channel_id   number generated always as identity constraint pk_channels primary key,
  channel_name varchar2(40) constraint nn_channels_name not null
                            constraint uq_channels_name unique
);

-- maps raw/renamed category names in the data to one canonical name
create table category_map (
  category_type  varchar2(10)  not null constraint ck_catmap_type check (category_type in ('PRODUCT','ISSUE')),
  raw_value      varchar2(250) not null,
  canonical_name varchar2(250) not null,
  reason         varchar2(200),
  constraint pk_category_map primary key (category_type, raw_value)
);

-- tunable numbers used by rules, triggers and the forecast
create table settings (
  setting_key   varchar2(40) constraint pk_settings primary key,
  setting_value number       constraint nn_settings_value not null,
  description   varchar2(200)
);

-- ---------- people -----------------------------------------------------------
create table app_users (
  user_id        number generated always as identity constraint pk_app_users primary key,
  username       varchar2(30)  constraint nn_users_username not null
                               constraint uq_users_username unique
                               constraint ck_users_username check (username = lower(username)),
  full_name      varchar2(100) constraint nn_users_fullname not null,
  email          varchar2(120) constraint uq_users_email unique
                               constraint ck_users_email check (email like '%_@_%._%'),
  role_id        number(2)     constraint nn_users_role not null
                               constraint fk_users_role references roles,
  state_code     char(2)       constraint fk_users_state references states,
  is_active      char(1) default 'Y' not null constraint ck_users_active check (is_active in ('Y','N')),
  open_count     number  default 0   not null constraint ck_users_open check (open_count >= 0),
  created_at     date    default sysdate not null,
  deactivated_at date
);

-- ---------- complaints -------------------------------------------------------
create table complaints (
  complaint_id        number generated always as identity constraint pk_complaints primary key,
  cfpb_id             number        constraint uq_complaints_cfpb unique,
  source              varchar2(10)  default 'LIVE' not null
                                    constraint ck_complaints_source check (source in ('HISTORICAL','LIVE')),
  consumer_id         number        constraint fk_compl_consumer references app_users,
  product_id          number        not null,
  sub_product_id      number        constraint fk_compl_subprod references sub_products,
  issue_id            number        not null,
  sub_issue_id        number        constraint fk_compl_subissue references sub_issues,
  company_id          number        not null constraint fk_compl_company references companies,
  channel_id          number        constraint fk_compl_channel references channels,
  state_code          char(2)       constraint fk_compl_state references states,
  zip3                varchar2(3)   constraint ck_compl_zip3 check (regexp_like(zip3, '^[0-9]{3}$')),
  narrative           clob,
  date_received       date          not null,
  date_sent           date,
  due_date            date,
  status              varchar2(12)  default 'NEW' not null
                                    constraint ck_compl_status check (status in
                                      ('NEW','ASSIGNED','IN_PROGRESS','RESPONDED','CLOSED','REOPENED')),
  assigned_officer_id number        constraint fk_compl_officer references app_users,
  assigned_at         date,
  response_id         number        constraint fk_compl_response references company_responses,
  response_date       date,
  timely              char(1)       constraint ck_compl_timely check (timely in ('Y','N')),
  disputed            char(1)       constraint ck_compl_disputed check (disputed in ('Y','N')),
  is_overdue          char(1) default 'N' not null constraint ck_compl_overdue check (is_overdue in ('Y','N')),
  resolution_note     varchar2(1000),
  closed_at           date,
  reopen_count        number default 0 not null,
  created_at          date default sysdate not null,
  -- rule 1 at table level too: the issue must belong to the product
  constraint fk_compl_product_issue foreign key (product_id, issue_id) references product_issues,
  -- rule 2 at table level too: a closed case has a response (and a note if it is a live case)
  constraint ck_compl_closed_resp check (status <> 'CLOSED' or response_id is not null),
  constraint ck_compl_closed_note check (status <> 'CLOSED' or source = 'HISTORICAL' or resolution_note is not null),
  constraint ck_compl_sent_after  check (date_sent is null or date_sent >= date_received)
);
create index ix_compl_product  on complaints(product_id);
create index ix_compl_issue    on complaints(issue_id);
create index ix_compl_company  on complaints(company_id);
create index ix_compl_state    on complaints(state_code);
create index ix_compl_officer  on complaints(assigned_officer_id, status);
create index ix_compl_consumer on complaints(consumer_id);
create index ix_compl_received on complaints(date_received);
create index ix_compl_status   on complaints(source, status);

-- every status / assignment / response change of a complaint
create table complaint_history (
  history_id     number generated always as identity constraint pk_complaint_history primary key,
  complaint_id   number not null constraint fk_hist_complaint references complaints,
  action         varchar2(30) not null,
  old_status     varchar2(12),
  new_status     varchar2(12),
  old_officer_id number,
  new_officer_id number,
  note           varchar2(1000),
  changed_by     varchar2(40) not null,
  changed_at     timestamp default systimestamp not null
);
create index ix_hist_complaint on complaint_history(complaint_id);

create table alerts (
  alert_id     number generated always as identity constraint pk_alerts primary key,
  alert_type   varchar2(12) not null constraint ck_alerts_type check (alert_type in
                 ('OVERDUE','ASSIGNMENT','CAPACITY','FORECAST','ACCOUNT','REOPENED')),
  complaint_id number constraint fk_alerts_complaint references complaints,
  recipient_id number constraint fk_alerts_recipient references app_users, -- null = all admins
  message      varchar2(500) not null,
  created_at   timestamp default systimestamp not null,
  is_read      char(1) default 'N' not null constraint ck_alerts_read check (is_read in ('Y','N'))
);
create index ix_alerts_recipient on alerts(recipient_id, is_read);

-- generic change log for users, products, issues and settings
create table audit_log (
  audit_id     number generated always as identity constraint pk_audit_log primary key,
  table_name   varchar2(30) not null,
  record_id    varchar2(60) not null,
  action       varchar2(6)  not null constraint ck_audit_action check (action in ('INSERT','UPDATE','DELETE')),
  change_detail varchar2(4000),
  changed_by   varchar2(40) not null,
  db_user      varchar2(30) default sys_context('USERENV','SESSION_USER') not null,
  changed_at   timestamp default systimestamp not null
);

-- ---------- prediction -------------------------------------------------------
create table forecast_runs (
  run_id          number generated always as identity constraint pk_forecast_runs primary key,
  run_at          timestamp default systimestamp not null,
  run_by          varchar2(40) not null,
  last_actual_month date not null,
  target_month    date not null,
  ma_mae          number,
  lt_mae          number,
  chosen_method   varchar2(12) constraint ck_frun_method check (chosen_method in ('MOVING_AVG','LINEAR_TREND')),
  capacity        number
);

create table forecasts (
  forecast_id  number generated always as identity constraint pk_forecasts primary key,
  run_id       number not null constraint fk_forecasts_run references forecast_runs,
  method       varchar2(12) not null constraint ck_fc_method check (method in ('MOVING_AVG','LINEAR_TREND')),
  target_month date   not null,
  predicted    number not null constraint ck_fc_pred check (predicted >= 0),
  actual       number,
  is_backtest  char(1) default 'N' not null constraint ck_fc_backtest check (is_backtest in ('Y','N')),
  is_chosen    char(1) default 'N' not null constraint ck_fc_chosen check (is_chosen in ('Y','N')),
  constraint uq_forecasts unique (run_id, method, target_month)
);

-- ---------- AI question log --------------------------------------------------
create table ai_questions (
  question_id  number generated always as identity constraint pk_ai_questions primary key,
  asked_by     varchar2(40) not null,
  question     varchar2(1000) not null,
  sql_used     varchar2(4000),
  answer       clob,
  asked_at     timestamp default systimestamp not null
);
