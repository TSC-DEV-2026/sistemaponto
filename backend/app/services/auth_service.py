import logging
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone

from jose import JWTError

from app.core.config import settings
from app.core.cpf import normalize_cpf, normalize_email
from app.core.exceptions import AppError
from app.core.security import (
    create_access_token,
    create_refresh_token,
    REUSE_GRACE_SECONDS,
    decode_refresh_token,
    hash_secret,
    new_secret,
    read_tenant_id,
    utcnow,
    validate_password,
)
from app.repositories.membership_repository import MembershipRepository
from app.repositories.refresh_token_repository import RefreshTokenRepository
from app.repositories.tenant_repository import TenantRepository
from app.schemas.auth import AccountUpdate, RegisterCreate, SessionOut
from app.schemas.tenant import TenantOut
from app.core.session_guard import forget_auth_version
from app.services.authenticator_client import AuthenticatorClient, RemotePerson
from app.services.company_defaults import ensure_company_defaults
from app.services.tenant_service import TenantService

logger = logging.getLogger("base.auth")


def _as_utc(value: datetime) -> datetime:
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value


@dataclass
class IssuedSession:
    access_token: str
    refresh_token: str
    csrf_token: str
    view: SessionOut


@dataclass
class RegisterResult:
    view: SessionOut
    session: IssuedSession | None


class AuthService:
    def __init__(
        self,
        tenants: TenantRepository,
        memberships: MembershipRepository,
        refreshes: RefreshTokenRepository,
        authenticator: AuthenticatorClient,
        tenant_service: TenantService,
    ) -> None:
        self.tenants = tenants
        self.memberships = memberships
        self.refreshes = refreshes
        self.authenticator = authenticator
        self.tenant_service = tenant_service

    def register(self, data: RegisterCreate) -> RegisterResult:
        validate_password(data.password)
        cpf = normalize_cpf(data.cpf)
        email = normalize_email(str(data.email))
        person_id, created = self.authenticator.upsert_person(
            cpf=cpf,
            email=email,
            full_name=data.full_name.strip(),
            password=data.password,
            redirect_url=settings.PUBLIC_APP_URL,
        )
        tenant = self.tenant_service.create_public(data.company_name)
        self.memberships.create(person_id=person_id, tenant_id=tenant.id, role="admin")
        self._defaults(tenant.id)
        person = self.authenticator.person_state(person_id)
        view = self._view(person, tenant.id if created else None, must_login=not created)
        if not created:
            logger.info("cadastro de cpf existente person_id=%s", person_id)
            return RegisterResult(view=view, session=None)
        logger.info("cadastro aceito person_id=%s", person_id)
        return RegisterResult(view=view, session=self._issue(person, tenant.id, view))

    def _defaults(self, tenant_id: int) -> None:
        db = getattr(self.tenants, "db", None)
        if db is not None:
            ensure_company_defaults(db, tenant_id)

    def login(self, cpf: str, password: str) -> IssuedSession:
        person = self.authenticator.verify(normalize_cpf(cpf), password)
        rows = self.memberships.list_by_person(person.person_id)
        if not rows:
            logger.info("login sem vínculo person_id=%s", person.person_id)
            raise AppError(403, "Sem vínculo neste sistema")
        tenant_id = rows[0].tenant_id if len(rows) == 1 else None
        logger.info("login aceito person_id=%s", person.person_id)
        return self._issue(person, tenant_id)

    def refresh(self, raw_refresh: str) -> IssuedSession:
        try:
            payload = decode_refresh_token(raw_refresh)
            person_id = int(payload["sub"])
            token_version = int(payload["auth_version"])
            tenant_id = read_tenant_id(payload)
        except (JWTError, KeyError, TypeError, ValueError):
            raise AppError(401, "Não autenticado") from None
        row = self.refreshes.get_by_hash(hash_secret(raw_refresh))
        if row is not None and row.revoked:
            self._reject_reused(row)
        if (
            row is None
            or row.expires_at <= utcnow()
            or row.person_id != person_id
            or row.auth_version != token_version
        ):
            raise AppError(401, "Não autenticado")
        try:
            person = self.authenticator.person_state(person_id)
        except AppError as exc:
            self.refreshes.revoke(row)
            if exc.status_code == 404:
                raise AppError(401, "Não autenticado") from None
            raise
        if not person.is_active or person.auth_version != row.auth_version:
            self.refreshes.revoke(row)
            logger.info("refresh revogado person_id=%s", person_id)
            raise AppError(401, "Não autenticado")
        if tenant_id is not None and self.memberships.get_by_person_and_tenant(person_id, tenant_id) is None:
            tenant_id = None
        self.refreshes.revoke(row)
        return self._issue(person, tenant_id)

    def switch_tenant(self, person_id: int, tenant_id: int) -> IssuedSession:
        membership = self.memberships.get_by_person_and_tenant(person_id, tenant_id)
        if membership is None:
            raise AppError(403, "Sem vínculo neste sistema")
        person = self.authenticator.person_state(person_id)
        if not person.is_active:
            raise AppError(403, "Pessoa inativa")
        self.refreshes.revoke_all(person_id)
        return self._issue(person, tenant_id)

    def _reject_reused(self, row) -> None:
        revoked_at = getattr(row, "revoked_at", None)
        if revoked_at is not None and utcnow() - _as_utc(revoked_at) < timedelta(seconds=REUSE_GRACE_SECONDS):
            raise AppError(401, "Não autenticado")
        self.refreshes.revoke_all(row.person_id)
        commit = getattr(self.refreshes, "commit", None)
        if callable(commit):
            commit()
        raise AppError(401, "Não autenticado")

    def logout(self, person_id: int) -> None:
        self.refreshes.revoke_all(person_id)
        logger.info("logout person_id=%s", person_id)

    def session_view(self, person_id: int, tenant_id: int | None) -> SessionOut:
        person = self.authenticator.person_state(person_id)
        if not person.is_active:
            raise AppError(403, "Pessoa inativa")
        if tenant_id is not None and self.memberships.get_by_person_and_tenant(person_id, tenant_id) is None:
            raise AppError(403, "Sem vínculo neste sistema")
        return self._view(person, tenant_id, must_login=False)

    def update_account(self, person_id: int, tenant_id: int | None, data: AccountUpdate) -> SessionOut:
        if tenant_id is None:
            raise AppError(403, "Sem permissão")
        if data.full_name is None and data.email is None:
            raise AppError(400, "Informe o nome ou o e-mail")
        current = self.session_view(person_id, tenant_id)
        full_name = data.full_name.strip() if data.full_name is not None else current.full_name
        email = normalize_email(str(data.email)) if data.email is not None else current.email
        self.authenticator.update_account(
            person_id,
            full_name=full_name,
            email=email,
            redirect_url=settings.PUBLIC_APP_URL,
        )
        return self.session_view(person_id, tenant_id)

    def leave_tenant(self, person_id: int, tenant_id: int | None) -> None:
        if tenant_id is None:
            raise AppError(403, "Sem permissão")
        row = self.memberships.get_by_person_and_tenant(person_id, tenant_id)
        if row is None:
            raise AppError(404, "Vínculo não encontrado")
        if row.role == "admin" and self.memberships.count_admins(tenant_id) <= 1:
            raise AppError(400, "A organização precisa de um administrador.")
        self.memberships.delete(row)
        logger.info("acesso removido person_id=%s tenant_id=%s", person_id, tenant_id)

    def forgot(self, email: str) -> None:
        self.authenticator.forgot_password(normalize_email(email), settings.PUBLIC_APP_URL)

    def reset_password(self, token: str, new_password: str) -> None:
        validate_password(new_password)
        self.authenticator.reset_password(token, new_password)

    def change_password(self, person_id: int, current_password: str, new_password: str) -> None:
        validate_password(new_password)
        self.authenticator.change_password(person_id, current_password, new_password)
        forget_auth_version(person_id)
        self.refreshes.revoke_all(person_id)

    def verify_email(self, token: str) -> None:
        self.authenticator.verify_email(token)

    def resend_verification(self, email: str) -> None:
        self.authenticator.resend_verification(normalize_email(email), settings.PUBLIC_APP_URL)

    def _issue(self, person: RemotePerson, tenant_id: int | None, view: SessionOut | None = None) -> IssuedSession:
        if view is None:
            view = self._view(person, tenant_id, must_login=False)
        access = create_access_token(person.person_id, person.auth_version, tenant_id)
        raw_refresh, expires_at = create_refresh_token(person.person_id, person.auth_version, tenant_id)
        self.refreshes.save(
            person_id=person.person_id,
            token_hash=hash_secret(raw_refresh),
            expires_at=expires_at,
            auth_version=person.auth_version,
        )
        return IssuedSession(
            access_token=access,
            refresh_token=raw_refresh,
            csrf_token=new_secret(),
            view=view,
        )

    def _view(self, person: RemotePerson, tenant_id: int | None, *, must_login: bool) -> SessionOut:
        rows = self.memberships.list_by_person(person.person_id)
        tenants: list[TenantOut] = []
        role: str | None = None
        active: TenantOut | None = None
        for row in rows:
            tenant = self.tenants.get_by_id(row.tenant_id)
            if tenant is None:
                continue
            item = TenantOut.model_validate(tenant)
            tenants.append(item)
            if tenant_id is not None and tenant.id == tenant_id:
                role = row.role
                active = item
        return SessionOut(
            person_id=person.person_id,
            full_name=person.full_name,
            email=person.email,
            cpf=person.cpf,
            email_verified=person.email_verified,
            role=role,
            active_tenant=active,
            tenants=tenants,
            must_login=must_login,
        )
