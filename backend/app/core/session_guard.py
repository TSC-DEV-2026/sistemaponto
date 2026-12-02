"""Confere se o access ainda corresponde à pessoa e a um refresh vivo."""

import time

from app.core.auth_events import log_sid_rejected
from app.core.exceptions import AppError
from app.db.session import SessionLocal
from app.repositories.refresh_token_repository import RefreshTokenRepository
from app.repositories.session_repository import SessionRepository
from app.services.authenticator_client import AuthenticatorClient

_TTL = 60.0
_cache: dict[int, tuple[int, float]] = {}


def forget_auth_version(person_id: int) -> None:
    _cache.pop(person_id, None)


def expected_auth_version(person_id: int) -> int:
    now = time.monotonic()
    hit = _cache.get(person_id)
    if hit is not None and now - hit[1] < _TTL:
        return hit[0]
    try:
        person = AuthenticatorClient().person_state(person_id)
    except AppError as exc:
        if exc.status_code == 403:
            _cache.pop(person_id, None)
            raise
        if exc.status_code == 404:
            _cache.pop(person_id, None)
            raise AppError(401, "Não autenticado") from None
        if hit is not None and exc.status_code >= 500:
            return hit[0]
        raise AppError(401, "Não autenticado") from None
    if not person.is_active:
        _cache.pop(person_id, None)
        raise AppError(403, "Pessoa inativa")
    _cache[person_id] = (person.auth_version, now)
    return person.auth_version


def assert_access_current(person_id: int, token_version: int, *, sid: str | None = None) -> None:
    expected = expected_auth_version(person_id)
    db = SessionLocal()
    try:
        refreshes = RefreshTokenRepository(db)
        sessions = SessionRepository(db)
        if sid and not sessions.is_active(sid):
            log_sid_rejected(person_id=person_id, sid=sid)
            raise AppError(401, "Não autenticado")
        if expected != token_version:
            refreshes.revoke_all(person_id)
            sessions.revoke_all(person_id)
            db.commit()
            raise AppError(401, "Não autenticado")
        if not refreshes.has_live(person_id, token_version, session_id=sid):
            raise AppError(401, "Não autenticado")
    except AppError:
        raise
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()
