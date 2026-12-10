create or replace procedure sp_classify_time_window as
begin
    update incidents
    set time_window = 'Morning'
    where extract(hour from incident_ts) between 6 and 11;

    update incidents
    set time_window = 'Afternoon'
    where extract(hour from incident_ts) between 12 and 16;

    update incidents
    set time_window = 'Evening'
    where extract(hour from incident_ts) between 17 and 21;

    update incidents
    set time_window = 'Late Night'
    where extract(hour from incident_ts) >= 22
       or extract(hour from incident_ts) <= 5;

    commit;
end;
/

