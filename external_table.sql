-- raw view of the CSV; no cleaning yet, every column is text

create table ext_borrowing (
    borrow_date  varchar2(30),
    user_id      varchar2(30),
    book_id      varchar2(30),
    exam_period  varchar2(30),
    hour_of_day  varchar2(30),
    day_of_week  varchar2(30),
    month_no     varchar2(30)
)
organization external (
    type oracle_loader
    default directory data_dir
    access parameters (
        records delimited by detected newline
        skip 1
        fields terminated by ','
        missing field values are null
    )
    location ('borrowing_sample_11000.csv')
)

reject limit unlimited;