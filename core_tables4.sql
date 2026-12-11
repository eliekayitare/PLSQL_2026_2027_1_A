-- Step 4: audit_log, notifications, load_report, stg_rejected_rows

-- who changed what and when
create table audit_log (
    audit_id    number generated always as identity,
    table_name  varchar2(30) not null,
    record_id   varchar2(40),
    action      varchar2(10) not null,
    changed_by  varchar2(60) not null,
    old_value   varchar2(4000),
    new_value   varchar2(4000),
    changed_at  timestamp default systimestamp not null,
    constraint audit_log_pk        primary key (audit_id),
    constraint audit_log_action_ck check (action in ('INSERT', 'UPDATE', 'DELETE', 'DECISION'))
);

create table notifications (
    notification_id  number generated always as identity,
    user_id          number not null,
    loan_id          number,
    type             varchar2(20) not null,
    message          varchar2(400) not null,
    status           varchar2(8) default 'NEW' not null,
    created_at       timestamp default systimestamp not null,
    constraint notifications_pk      primary key (notification_id),
    constraint notifications_user_fk foreign key (user_id) references app_users (user_id),
    constraint notifications_loan_fk foreign key (loan_id) references loans (loan_id),
    constraint notifications_type_ck check (type in ('DUE_SOON', 'OVERDUE', 'RESERVATION_READY', 'DEMAND_WARNING')),
    constraint notifications_stat_ck check (status in ('NEW', 'READ'))
);

-- one row per load run, used for the loaded over rejected report
create table load_report (
    run_id         number generated always as identity,
    started_at     timestamp default systimestamp not null,
    finished_at    timestamp,
    rows_read      number default 0 not null,
    rows_loaded    number default 0 not null,
    rows_rejected  number default 0 not null,
    notes          varchar2(400),
    constraint load_report_pk     primary key (run_id),
    constraint load_report_cnt_ck check (rows_read >= 0 and rows_loaded >= 0 and rows_rejected >= 0)
);

-- bad CSV rows are kept as raw text, with the reason they were rejected
create table stg_rejected_rows (
    reject_id         number generated always as identity,
    run_id            number not null,
    raw_borrow_date   varchar2(30),
    raw_user_id       varchar2(30),
    raw_book_id       varchar2(30),
    raw_exam_period   varchar2(30),
    raw_hour_of_day   varchar2(30),
    raw_day_of_week   varchar2(30),
    raw_month         varchar2(30),
    reject_reason     varchar2(200) not null,
    rejected_at       timestamp default systimestamp not null,
    constraint stg_rejected_pk     primary key (reject_id),
    constraint stg_rejected_run_fk foreign key (run_id) references load_report (run_id)
);

create index idx_audit_table_record on audit_log (table_name, record_id);
create index idx_notif_user_status  on notifications (user_id, status);
create index idx_rejected_run_id    on stg_rejected_rows (run_id);