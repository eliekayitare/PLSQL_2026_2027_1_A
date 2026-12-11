-- Step 3: loan_rules, exam_periods, renewals, fines, reservations

-- settings the PL/SQL rules will read, so a rule can be changed without editing code

create table loan_rules (
    rule_key     varchar2(30),
    rule_value   number not null,
    description  varchar2(200),
    constraint loan_rules_pk primary key (rule_key)
);

create table exam_periods (
    period_id   number generated always as identity,
    start_date  date not null,
    end_date    date not null,
    constraint exam_periods_pk       primary key (period_id),
    constraint exam_periods_start_uq unique (start_date),
    constraint exam_periods_dates_ck check (end_date >= start_date)
);

create table renewals (
    renewal_id    number generated always as identity,
    loan_id       number not null,
    old_due_date  date not null,
    new_due_date  date not null,
    approved_by   number not null,
    renewed_at    date default sysdate not null,
    constraint renewals_pk          primary key (renewal_id),
    constraint renewals_loan_fk     foreign key (loan_id)     references loans (loan_id),
    constraint renewals_approver_fk foreign key (approved_by) references app_users (user_id),
    constraint renewals_dates_ck    check (new_due_date > old_due_date)
);

-- a fine per loan
create table fines (
    fine_id     number generated always as identity,
    loan_id     number not null,
    amount      number(10,2) not null,
    status      varchar2(10) default 'UNPAID' not null,
    created_at  date default sysdate not null,
    paid_at     date,
    constraint fines_pk        primary key (fine_id),
    constraint fines_loan_uq   unique (loan_id),
    constraint fines_loan_fk   foreign key (loan_id) references loans (loan_id),
    constraint fines_amount_ck check (amount >= 0),
    constraint fines_status_ck check (status in ('UNPAID', 'PAID')),
    constraint fines_paid_ck   check (status <> 'PAID' or paid_at is not null)
);

create table reservations (
    reservation_id  number generated always as identity,
    book_id         number not null,
    user_id         number not null,
    status          varchar2(10) default 'WAITING' not null,
    reserved_at     date default sysdate not null,
    constraint reservations_pk        primary key (reservation_id),
    constraint reservations_book_fk   foreign key (book_id) references books (book_id),
    constraint reservations_user_fk   foreign key (user_id) references app_users (user_id),
    constraint reservations_status_ck check (status in ('WAITING', 'READY', 'FULFILLED', 'CANCELLED'))
);

create index idx_renewals_loan_id        on renewals (loan_id);
create index idx_reservations_book_stat  on reservations (book_id, status);
create index idx_reservations_user_id    on reservations (user_id);
create index idx_fines_status            on fines (status);

insert into loan_rules values ('MAX_ACTIVE_LOANS', 5,   'Most active loans one student may have');
insert into loan_rules values ('LOAN_DAYS',        14,  'Normal loan period in days');
insert into loan_rules values ('EXAM_LOAN_DAYS',   7,   'Loan period in days when the loan starts in an exam period');
insert into loan_rules values ('MAX_RENEWALS',     2,   'Most renewals per loan');
insert into loan_rules values ('RENEWAL_DAYS',     7,   'Days added by each renewal');
insert into loan_rules values ('FINE_PER_DAY',     100, 'Fine for each day a book is late');
insert into loan_rules values ('FINE_CAP',         5000, 'Highest fine for one loan');

commit;