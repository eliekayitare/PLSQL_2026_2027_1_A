create table staging_crimes (
    raw_id varchar2(30),
    case_number varchar2(20),
    incident_date_str varchar2(35),
    block varchar2(100),
    primary_type varchar2(60),
    location_description varchar2(100),
    arrest_flag varchar2(10),
    district_code varchar2(10)
);

create table districts (
    district_id number primary key,
    district_code varchar2(10) unique not null,
    district_name varchar2(60) not null,
    alert_status varchar2(20) default 'NORMAL' check (alert_status in ('NORMAL', 'ELEVATED', 'HIGH ALERT'))
);

create table crime_categories (
    category_id number primary key,
    primary_type varchar2(60) unique not null,
    severity_level number(1) not null check (severity_level between 1 and 5)
);

create table incidents (
    incident_id number primary key,
    case_number varchar2(20) unique not null,
    incident_ts timestamp not null,
    time_window varchar2(20) not null check (time_window in ('Morning', 'Afternoon', 'Evening', 'Late Night')),
    street_block varchar2(100) not null,
    location_type varchar2(100),
    arrest_made char(1) default 'N' check (arrest_made in ('Y', 'N')),
    category_id number not null references crime_categories(category_id),
    district_id number not null references districts(district_id)
);

create table district_safety_summary (
    summary_id number primary key,
    district_id number not null references districts(district_id),
    time_window varchar2(20) not null,
    total_incidents number default 0,
    arrest_rate_pct number(5,2) default 0,
    last_updated timestamp default systimestamp,
    constraint uq_dist_window unique (district_id, time_window)
);

create sequence incidents_seq
start with 1
increment by 1
nocache
nocycle;

create sequence district_safety_summary_seq
start with 1
increment by 1
nocache
nocycle;