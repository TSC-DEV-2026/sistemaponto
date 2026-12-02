import logging
from datetime import date
from uuid import uuid4

from app.core.config import settings
from app.core.exceptions import AppError
from app.core.images import image_content_type
from app.core.object_keys import key_belongs_to_tenant

logger = logging.getLogger("base.storage")

MAX_BYTES = 10 * 1024 * 1024
ALLOWED_CONTENT_TYPES = {
    "image/png": "png",
    "image/jpeg": "jpg",
    "application/pdf": "pdf",
    "text/plain": "txt",
    "application/zip": "zip",
}


def object_key(tenant_id: int, folder: str, extension: str) -> str:
    ext = extension.lower().lstrip(".")
    return f"{tenant_id}/{folder}/{uuid4().hex}.{ext}"


def _disposition(content_type: str) -> str:
    if content_type.startswith("image/"):
        return "inline"
    return "attachment"


class StorageService:
    """Único ponto que fala com o Cloudflare R2. A tela de upload ainda não usa."""

    _shared_client = None

    def validate_upload(self, content_type: str, size: int) -> str:
        extension = ALLOWED_CONTENT_TYPES.get(content_type)
        if extension is None:
            raise AppError(400, "Tipo de arquivo não permitido")
        if size < 1 or size > MAX_BYTES:
            raise AppError(400, "Tamanho de arquivo inválido")
        return extension

    def build_key(self, tenant_id: int, folder: str, content_type: str, size: int) -> str:
        extension = self.validate_upload(content_type, size)
        return object_key(tenant_id, folder, extension)

    def _client(self):
        if not settings.R2_BUCKET or not settings.R2_ENDPOINT or not settings.R2_ACCESS_KEY_ID:
            raise AppError(503, "Armazenamento não configurado")
        if StorageService._shared_client is not None:
            return StorageService._shared_client
        import boto3

        StorageService._shared_client = boto3.client(
            "s3",
            endpoint_url=settings.R2_ENDPOINT,
            aws_access_key_id=settings.R2_ACCESS_KEY_ID,
            aws_secret_access_key=settings.R2_SECRET_ACCESS_KEY,
            region_name="auto",
        )
        return StorageService._shared_client

    def upload(self, *, tenant_id: int, folder: str, content_type: str, body: bytes) -> str:
        key = self.build_key(tenant_id, folder, content_type, size=len(body))
        return self._put(key, body, content_type, tenant_id=tenant_id)

    def save_punch(self, day: date, body: bytes) -> str:
        content_type = image_content_type(body)
        extension = self.validate_upload(content_type, len(body))
        key = f"marcacoes/{day.isoformat()}/{uuid4().hex}.{extension}"
        return self._put(key, body, content_type)

    def save_reference(self, body: bytes) -> str:
        content_type = image_content_type(body)
        extension = self.validate_upload(content_type, len(body))
        key = f"referencias/{uuid4().hex}.{extension}"
        return self._put(key, body, content_type)

    def _put(self, key: str, body: bytes, content_type: str, tenant_id: int | None = None) -> str:
        self._client().put_object(
            Bucket=settings.R2_BUCKET,
            Key=key,
            Body=body,
            ContentType=content_type,
            ContentDisposition=_disposition(content_type),
        )
        logger.info("objeto gravado tenant_id=%s", tenant_id)
        return key

    def presign_get(self, key: str, expires_in: int = 60, *, tenant_id: int | None = None) -> str:
        if tenant_id is not None and not key_belongs_to_tenant(key, tenant_id):
            raise AppError(404, "Arquivo não encontrado")
        content_type = "application/octet-stream"
        lower = key.lower()
        if lower.endswith(".png"):
            content_type = "image/png"
        elif lower.endswith(".jpg") or lower.endswith(".jpeg"):
            content_type = "image/jpeg"
        elif lower.endswith(".pdf"):
            content_type = "application/pdf"
        return self._client().generate_presigned_url(
            "get_object",
            Params={
                "Bucket": settings.R2_BUCKET,
                "Key": key,
                "ResponseContentType": content_type,
                "ResponseContentDisposition": _disposition(content_type),
            },
            ExpiresIn=expires_in,
        )
