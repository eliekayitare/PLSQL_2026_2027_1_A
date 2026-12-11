-- Step 2: book_copies and loans

create table book_copies (
    copy_id     number generated always as identity,
    book_id     number not null,
    status      varchar2(10) default 'AVAILABLE' not null,
    created_at  timestamp default systimestamp not null,
    constraint book_copies_pk        primary key (copy_id),
    constraint book_copies_book_fk   foreign key (book_id) references books (book_id),
    constraint book_copies_status_ck check (status in ('AVAILABLE', 'ON_LOAN', 'LOST'))
);

-- loan_date keeps the hour from the dataset, so these are date columns with a time part
create table loans (
    loan_id        number generated always as identity,
    copy_id        number not null,
    user_id        number not null,
    issued_by      number,
    loan_date      date not null,
    due_date       date not null,
    return_date    date,
    status         varchar2(10) default 'ACTIVE' not null,
    renewal_count  number(1) default 0 not null,
    source         varchar2(10) default 'SYSTEM' not null,
    constraint loans_pk            primary key (loan_id),
    constraint loans_copy_fk       foreign key (copy_id)   references book_copies (copy_id),
    constraint loans_user_fk       foreign key (user_id)   references app_users (user_id),
    constraint loans_issued_by_fk  foreign key (issued_by) references app_users (user_id),
    constraint loans_status_ck     check (status in ('ACTIVE', 'RETURNED', 'OVERDUE', 'ARCHIVED')),
    constraint loans_source_ck     check (source in ('IMPORTED', 'SYSTEM')),
    constraint loans_renewals_ck   check (renewal_count between 0 and 2),
    constraint loans_due_ck        check (due_date >= loan_date),
    constraint loans_return_ck     check (return_date is null or return_date >= loan_date),
    constraint loans_returned_ck   check (status <> 'RETURNED' or return_date is not null)
);

create index idx_copies_book_id  on book_copies (book_id);
create index idx_loans_copy_id   on loans (copy_id);
create index idx_loans_user_id   on loans (user_id);
create index idx_loans_status_due on loans (status, due_date);