import logging

import httpx

from app.core.config import settings
from app.core.exceptions import AppError

logger = logging.getLogger("sistemaponto.helper")


class HelperClient:
    def mint_widget_session(
        self,
        *,
        person_id: int,
        full_name: str,
        company_label: str,
        tenant_id: int,
    ) -> dict:
        base = (settings.HELPER_BASE_URL or "").rstrip("/")
        key = (settings.HELPER_API_KEY or "").strip()
        if not base or not key:
            raise AppError(503, "Atendimento não configurado")
        url = f"{base}/api/v1/internal/widget/sessions"
        try:
            response = httpx.post(
                url,
                headers={"X-Api-Key": key, "Content-Type": "application/json"},
                json={
                    "person_id": person_id,
                    "full_name": full_name,
                    "company_label": company_label,
                    "tenant_id": tenant_id,
                },
                timeout=15.0,
            )
        except httpx.HTTPError as exc:
            logger.warning("falha ao falar com Helper: %s", exc)
            raise AppError(502, "Não foi possível abrir o atendimento") from exc
        if response.status_code >= 400:
            detail = "Não foi possível abrir o atendimento"
            try:
                payload = response.json()
                if isinstance(payload, dict) and payload.get("error", {}).get("message"):
                    detail = str(payload["error"]["message"])
            except Exception:
                pass
            raise AppError(502 if response.status_code >= 500 else response.status_code, detail)
        data = response.json().get("data") or {}
        public = (settings.HELPER_PUBLIC_URL or base).rstrip("/")
        api_base = public if public.endswith("/api/v1") else f"{public}/api/v1"
        return {
            "access_token": data.get("access_token"),
            "token_type": data.get("token_type") or "Bearer",
            "expires_at": data.get("expires_at"),
            "api_base": api_base,
        }
