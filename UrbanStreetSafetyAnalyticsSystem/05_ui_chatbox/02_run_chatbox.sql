set serveroutput on
set verify off
accept user_prompt prompt 'ask safety assistant (or type help): '
exec sp_safety_chatbox('&user_prompt');