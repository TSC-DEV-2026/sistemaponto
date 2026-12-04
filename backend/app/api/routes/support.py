from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.api.dependencies.auth import Actor, require_staff
from app.api.dependencies.database import get_db
from app.api.responses import json_data
from app.core.exceptions import AppError
from app.repositories.tenant_repository import TenantRepository
from app.schemas.common import Envelope
from app.schemas.support import SupportSessionOut
from app.services.authenticator_client import AuthenticatorClient
from app.services.helper_client import HelperClient

router = APIRouter(prefix="/support", tags=["support"])


@router.post(
    "/session",
    response_model=Envelope[SupportSessionOut],
    summary="Abrir sessão do chat de atendimento",
    description="Somente admin ou gestor. Devolve token Bearer para o balão falar com o Helper.",
    status_code=201,
)
def create_support_session(
    actor: Actor = Depends(require_staff),
    db: Session = Depends(get_db),
):
    assert actor.tenant_id is not None
    tenant = TenantRepository(db).get_by_id(actor.tenant_id)
    if tenant is None:
        raise AppError(404, "Organização não encontrada")
    person = AuthenticatorClient().person_state(actor.person_id)
    session = HelperClient().mint_widget_session(
        person_id=actor.person_id,
        full_name=person.full_name,
        company_label=tenant.name,
        tenant_id=actor.tenant_id,
    )
    if not session.get("access_token"):
        raise AppError(502, "Não foi possível abrir o atendimento")
    return json_data(SupportSessionOut.model_validate(session).model_dump(mode="json"), status_code=201)
