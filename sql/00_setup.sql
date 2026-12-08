create user agrirain identified by agrirain123
  default tablespace users
  quota unlimited on users;

grant create session, create table, create view, create procedure,
      create trigger, create sequence, create type to agrirain;

create or replace directory agrirain_dir as 'C:\agrirain\data';

grant read, write on directory agrirain_dir to agrirain;
