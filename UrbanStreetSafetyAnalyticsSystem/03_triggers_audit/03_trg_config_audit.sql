create or replace trigger trg_districts_audit
after update of alert_status on districts
for each row
begin
    insert into audit_log (audit_id, table_name, operation_type, record_id, old_value, new_value)
    values (
        audit_log_seq.nextval,
        'DISTRICTS',
        'UPDATE',
        :new.district_id,
        'alert_status: ' || :old.alert_status,
        'alert_status: ' || :new.alert_status
    );
end;
/

create or replace trigger trg_crime_categories_audit
after update of severity_level on crime_categories
for each row
begin
    insert into audit_log (audit_id, table_name, operation_type, record_id, old_value, new_value)
    values (
        audit_log_seq.nextval,
        'CRIME_CATEGORIES',
        'UPDATE',
        :new.category_id,
        'severity_level: ' || :old.severity_level,
        'severity_level: ' || :new.severity_level
    );
end;
/