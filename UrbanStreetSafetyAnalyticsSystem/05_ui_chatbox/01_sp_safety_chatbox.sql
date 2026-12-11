create or replace procedure sp_safety_chatbox (
    p_question in varchar2
) is
    v_q varchar2(500) := lower(trim(p_question));
begin
    dbms_output.put_line('you: ' || p_question);

    if v_q like '%help%' or v_q like '%menu%' then
        dbms_output.put_line('bot: ask about "district ranking", "alert status", "predict risk", "time window", or "audit log".');

    elsif v_q like '%rank%' or v_q like '%risk%' and v_q not like '%predict%' then
        dbms_output.put_line('bot: top district risk rankings:');
        for r in (select risk_rank, district_name, total_incidents, alert_status from vw_district_risk_ranking order by risk_rank) loop
            dbms_output.put_line('  #' || r.risk_rank || ' ' || r.district_name || ' | incidents: ' || r.total_incidents || ' | status: ' || r.alert_status);
        end loop;

    elsif v_q like '%predict%' or v_q like '%outlook%' then
        dbms_output.put_line('bot: 7-day district risk outlook:');
        sp_predict_district_risk(7);

    elsif v_q like '%alert%' then
        dbms_output.put_line('bot: current district alert levels:');
        for r in (select district_id, district_name, fn_current_alert_level(district_id) as status from districts order by district_id) loop
            dbms_output.put_line('  ' || r.district_name || ' -> ' || r.status);
        end loop;

    elsif v_q like '%time%' or v_q like '%window%' then
        dbms_output.put_line('bot: incidents by time window:');
        for r in (select time_window, sum(incident_count) as total from vw_timewindow_crime_analytics group by time_window order by total desc) loop
            dbms_output.put_line('  ' || r.time_window || ': ' || r.total || ' incidents');
        end loop;

    elsif v_q like '%audit%' or v_q like '%log%' then
        dbms_output.put_line('bot: latest audit log entries:');
        for r in (select * from (select audit_id, table_name, operation_type, record_id from audit_log order by audit_id desc) where rownum <= 5) loop
            dbms_output.put_line('  [' || r.audit_id || '] ' || r.table_name || ' ' || r.operation_type || ' (id ' || r.record_id || ')');
        end loop;

    else
        dbms_output.put_line('bot: sorry, i did not catch that. type "help" to see what you can ask.');
    end if;
end;
/