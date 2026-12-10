create or replace trigger trg_incidents_audit
after insert or update or delete on incidents
for each row
declare
    v_op varchar2(10);
    v_rec_id varchar2(50);
    v_old varchar2(200);
    v_new varchar2(200);
begin
    if inserting then
        v_op := 'INSERT';
        v_rec_id := :new.incident_id;
        v_new := :new.case_number || ' | arrest: ' || :new.arrest_made;
    elsif updating then
        v_op := 'UPDATE';
        v_rec_id := :new.incident_id;
        v_old := 'arrest: ' || :old.arrest_made;
        v_new := 'arrest: ' || :new.arrest_made;
    else
        v_op := 'DELETE';
        v_rec_id := :old.incident_id;
        v_old := :old.case_number;
    end if;

    insert into audit_log (audit_id, table_name, operation_type, record_id, old_value, new_value)
    values (audit_log_seq.nextval, 'INCIDENTS', v_op, v_rec_id, v_old, v_new);
end;
/