create or replace function fn_classify_time_window (
    p_timestamp in timestamp
) return varchar2
is
    v_hour number;
    v_window varchar2(20);
begin
    if p_timestamp is null then
        return 'Late Night';
    end if;

    v_hour := extract(hour from p_timestamp);

    if v_hour between 6 and 11 then
        v_window := 'Morning';
    elsif v_hour between 12 and 16 then
        v_window := 'Afternoon';
    elsif v_hour between 17 and 21 then
        v_window := 'Evening';
    else
        v_window := 'Late Night';
    end if;

    return v_window;
end;
/