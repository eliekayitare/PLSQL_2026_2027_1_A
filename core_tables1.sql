-- Step 1: roles, categories, app_users, books

create table roles (
    role_id    number(2),
    role_name  varchar2(20) not null,
    constraint roles_pk      primary key (role_id),
    constraint roles_name_uq unique (role_name),
    constraint roles_name_ck check (role_name in ('STUDENT', 'LIBRARIAN', 'ADMIN'))
);

create table categories (
    category_id    number generated always as identity,
    category_name  varchar2(60) not null,
    constraint categories_pk      primary key (category_id),
    constraint categories_name_uq unique (category_name)
);

-- user_id comes from the dataset, means we don't have identity column here
create table app_users (

    user_id     number,
    full_name   varchar2(100) not null,
    email       varchar2(120),
    role_id     number(2) not null,
    status      varchar2(10) default 'ACTIVE' not null,
    created_at  timestamp default systimestamp not null,
    constraint app_users_pk        primary key (user_id),
    constraint app_users_email_uq  unique (email),
    constraint app_users_role_fk   foreign key (role_id) references roles (role_id),
    constraint app_users_status_ck check (status in ('ACTIVE', 'INACTIVE'))
);

-- book_id comes from the dataset; title is a placeholder because the data doesn't have it
create table books (

    book_id      number,
    title        varchar2(200) not null,
    category_id  number not null,
    created_at   timestamp default systimestamp not null,
    constraint books_pk          primary key (book_id),
    constraint books_category_fk foreign key (category_id) references categories (category_id)
);


create index idx_users_role_id     on app_users (role_id);
create index idx_books_category_id on books (category_id);

insert into roles (role_id, role_name) values (1, 'STUDENT');
insert into roles (role_id, role_name) values (2, 'LIBRARIAN');
insert into roles (role_id, role_name) values (3, 'ADMIN');
insert into categories (category_name) values ('Uncategorised');
commit;