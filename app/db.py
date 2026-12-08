"""Database helpers for the Streamlit app: one connection pool, reads from the views, and calls to the PL/SQL packages that turn an ORA-20xxx rule error into a readable message."""

import os
from pathlib import Path

import oracledb
import pandas as pd
import streamlit as st
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parent.parent / '.env')


class RuleError(Exception):
    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message

    def __str__(self):
        return f'ORA-{self.code:05d}: {self.message}'


@st.cache_resource
def pool():
    return oracledb.create_pool(user=os.environ['ORACLE_USER'],
                                password=os.environ['ORACLE_PASSWORD'],
                                dsn=os.environ['ORACLE_DSN'],
                                min=1, max=4, increment=1)


def read(sql, **params):
    with pool().acquire() as conn, conn.cursor() as cur:
        cur.execute(sql, params)
        columns = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=columns)


def to_rule_error(error):
    detail = error.args[0]
    first_line = detail.message.splitlines()[0]
    message = first_line.split(': ', 1)[1] if first_line.startswith('ORA-') else first_line
    return RuleError(detail.code, message)


def call(procedure, *args, out=()):
    with pool().acquire() as conn, conn.cursor() as cur:
        out_vars = [cur.var(t) for t in out]
        try:
            cur.callproc(procedure, list(args) + out_vars)
            conn.commit()
        except oracledb.DatabaseError as error:
            conn.rollback()
            raise to_rule_error(error) from None
    values = [v.getvalue() for v in out_vars]
    return values[0] if len(values) == 1 else values


def login(username):
    user_id, full_name, role = call('pkg_users.login', username, out=(int, str, str))
    actions = read("""SELECT rp.action FROM role_permissions rp
                      JOIN users u ON u.role_id = rp.role_id WHERE u.user_id = :u""", u=user_id)
    return {'user_id': user_id, 'username': username.strip().lower(), 'full_name': full_name,
            'role': role, 'actions': set(actions.action)}
