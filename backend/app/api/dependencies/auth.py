from dataclasses import dataclass

from fastapi import Depends, Request
from sqlalchemy.orm import Session

from app.api.dependencies.database import get_db
from app.core.auth_events import log_sid_rejected
from app.core.exceptions import AppError
from app.core.security import JWTError, access_cookie, decode_access_token, read_tenant_id
from app.core.session_guard import assert_access_current
from app.repositories.membership_repository import MembershipRepository


@dataclass
class Actor:
    person_id: int
    auth_version: int
    tenant_id: int | None
    sid: str | None = None
    role: str | None = None


def read_access_token(request: Request) -> str | None:
    header = request.headers.get("authorization", "")
    if header.lower().startswith("bearer "):
        token = header[7:].strip()
        return token or None
    return request.cookies.get(access_cookie())


def get_actor(request: Request) -> Actor:
    token = read_access_token(request)
    if not token:
        raise AppError(401, "Não autenticado")
    try:
        payload = decode_access_token(token)
        person_id = int(payload["sub"])
        token_version = int(payload["auth_version"])
        tenant_id = read_tenant_id(payload)
        sid = str(payload["sid"]) if payload.get("sid") else None
    except (JWTError, KeyError, TypeError, ValueError):
        raise AppError(401, "Não autenticado") from None
    assert_access_current(person_id, token_version, sid=sid)
    request.state.sid = sid
    return Actor(person_id=person_id, auth_version=token_version, tenant_id=tenant_id, sid=sid)


def optional_actor(request: Request) -> Actor | None:
    if read_access_token(request) is None:
        return None
    try:
        return get_actor(request)
    except AppError:
        return None


def require_tenant(request: Request, db: Session = Depends(get_db)) -> Actor:
    actor = get_actor(request)
    if actor.tenant_id is None:
        raise AppError(403, "Escolha uma organização")
    membership = MembershipRepository(db).get_by_person_and_tenant(actor.person_id, actor.tenant_id)
    if membership is None:
        raise AppError(403, "Sem vínculo neste sistema")
    actor.role = membership.role
    return actor


def require_admin(actor: Actor = Depends(require_tenant)) -> Actor:
    if actor.role != "admin":
        raise AppError(403, "Sem permissão")
    return actor


def require_staff(actor: Actor = Depends(require_tenant)) -> Actor:
    if actor.role not in {"admin", "manager"}:
        raise AppError(403, "Sem permissão")
    return actor
