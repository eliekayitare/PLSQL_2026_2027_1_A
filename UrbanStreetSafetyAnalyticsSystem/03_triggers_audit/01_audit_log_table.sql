create sequence audit_log_seq
    start with 1
    increment by 1
    nocache
    nocycle;

create table audit_log (
    audit_id number primary key,
    table_name varchar2(50) not null,
    operation_type varchar2(10) not null check (operation_type in ('INSERT', 'UPDATE', 'DELETE')),
    record_id varchar2(100),
    old_value varchar2(4000),
    new_value varchar2(4000),
    changed_by varchar2(100) default user not null,
    changed_at timestamp default systimestamp not null
);