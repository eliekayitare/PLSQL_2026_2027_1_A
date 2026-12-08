-- =============================================================================
-- 00_setup_users.sql   (run ONCE as SYSDBA)
-- Consumer Complaint Resolution System (CCRS) - 26591 Rutaro Ngabonziza Didace
--
-- Creates:
--   CCRS     : schema owner (all tables, packages, triggers, views)
--   CCRS_AI  : read-only schema for the "Ask your system" feature. It can only
--              SELECT from the V_AI_* views, so the AI can never change data.
--   CCRS_DATA_DIR : directory object that points at the CSV for the external table
--
--   sqlplus / as sysdba @sql/00_setup_users.sql
-- =============================================================================
whenever sqlerror exit failure
alter session set container = XEPDB1;

-- drop old copies so the script can be re-run
declare
  procedure drop_user(p varchar2) is
  begin
    execute immediate 'drop user ' || p || ' cascade';
  exception when others then
    if sqlcode != -1918 then raise; end if;   -- ORA-01918 user does not exist
  end;
begin
  drop_user('CCRS_AI');
  drop_user('CCRS');
end;
/

create user ccrs identified by "Ccrs2026"
  default tablespace users quota unlimited on users;
grant create session, create table, create view, create sequence,
      create procedure, create trigger, create type, create job,
      create synonym to ccrs;

create user ccrs_ai identified by "CcrsAi2026"
  default tablespace users quota 10m on users;
grant create session, create procedure to ccrs_ai;
grant execute on sys.utl_http to ccrs_ai;

-- folder that holds Consumer_Complaints.csv. It is outside the user profile because the Oracle service account (NT SERVICE\OracleServiceXE) cannot read inside C:\Users. Grant it access:  icacls C:\ccrs_data /grant "NT SERVICE\OracleServiceXE:(OI)(CI)M"
create or replace directory ccrs_data_dir as
  'C:\ccrs_data';
grant read, write on directory ccrs_data_dir to ccrs;

-- allow CCRS_AI to call the local Ollama server (http://localhost:11434)
begin
  for h in (select column_value host from table(sys.odcivarchar2list('localhost', '127.0.0.1'))) loop
    dbms_network_acl_admin.append_host_ace(
      host       => h.host,
      lower_port => 11434,
      upper_port => 11434,
      ace        => xs$ace_type(privilege_list => xs$name_list('http'),
                                principal_name => 'CCRS_AI',
                                principal_type => xs_acl.ptype_db));
  end loop;
end;
/

prompt Users CCRS and CCRS_AI created.
exit
