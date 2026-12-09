"""Keep authenticated Oracle sessions in this local server process."""
import secrets
import threading
import time
from contextlib import contextmanager

_registry = {}
_registry_lock = threading.RLock()
_idle_seconds = 30 * 60


class SessionExpired(Exception):
    pass


def create(connection):
    prune()
    token = secrets.token_urlsafe(32)
    with _registry_lock:
        _registry[token] = {"connection": connection, "lock": threading.RLock(), "used": time.monotonic()}
    return token


@contextmanager
def use(token):
    with _registry_lock:
        record = _registry.get(token)
    if record is None:
        raise SessionExpired("Session has ended")
    with record["lock"]:
        with _registry_lock:
            if _registry.get(token) is not record or time.monotonic() - record["used"] > _idle_seconds:
                _registry.pop(token, None)
                record["connection"].close()
                raise SessionExpired("Session has expired")
            record["used"] = time.monotonic()
        yield record["connection"]


def remove(token):
    with _registry_lock:
        record = _registry.pop(token, None)
    if record:
        with record["lock"]:
            record["connection"].close()


def close_all():
    with _registry_lock:
        tokens = list(_registry)
    for token in tokens:
        remove(token)


def prune():
    now = time.monotonic()
    with _registry_lock:
        expired = [token for token, record in _registry.items()
                   if now - record['used'] > _idle_seconds]
    for token in expired:
        remove(token)


def _periodic_cleanup():
    while True:
        time.sleep(60)
        prune()


threading.Thread(target=_periodic_cleanup, daemon=True).start()
