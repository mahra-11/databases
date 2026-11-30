"""Database access: one PyMySQL connection per request, plus small query helpers.

Every query in the application goes through these helpers and passes user input
as parameters (%s placeholders), never by string formatting, so the driver
escapes all values and SQL injection is not possible.
"""
import pymysql
from flask import g

import config

# MySQL error number for SIGNAL SQLSTATE '45000' (raised by our triggers).
TRIGGER_ERROR = 1644


class InputError(ValueError):
    """Raised when a form value or action is invalid; the message is shown to the user."""


def trigger_message(exc):
    """If exc is a SIGNAL raised by one of our triggers, return its message, else None."""
    if isinstance(exc, pymysql.err.MySQLError) and exc.args and exc.args[0] == TRIGGER_ERROR:
        return exc.args[1]
    return None


def get_db():
    if "db" not in g:
        g.db = pymysql.connect(
            host=config.DB_HOST,
            port=config.DB_PORT,
            user=config.DB_USER,
            password=config.DB_PASSWORD,
            database=config.DB_NAME,
            charset="utf8mb4",
            cursorclass=pymysql.cursors.DictCursor,
            autocommit=False,
        )
    return g.db


def close_db(_exc=None):
    conn = g.pop("db", None)
    if conn is not None:
        conn.close()


def query_all(sql, args=()):
    with get_db().cursor() as cur:
        cur.execute(sql, args)
        return cur.fetchall()


def query_one(sql, args=()):
    with get_db().cursor() as cur:
        cur.execute(sql, args)
        return cur.fetchone()


def execute(sql, args=()):
    """Run an INSERT/UPDATE/DELETE and commit. Returns the last inserted id.
    If a trigger refuses the change, raises InputError with the trigger's message."""
    conn = get_db()
    try:
        with conn.cursor() as cur:
            cur.execute(sql, args)
            last_id = cur.lastrowid
        conn.commit()
        return last_id
    except Exception as exc:
        conn.rollback()
        message = trigger_message(exc)
        if message:
            raise InputError(message) from exc
        raise


def call_proc(name, args=()):
    """CALL a stored procedure and return the rows of its result.
    name is always a fixed procedure name from our code, never user input."""
    placeholders = ", ".join(["%s"] * len(args))
    with get_db().cursor() as cur:
        cur.execute("CALL {}({})".format(name, placeholders), args)
        return cur.fetchall()
