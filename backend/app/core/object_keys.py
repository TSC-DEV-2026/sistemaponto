"""Regras de chave de objeto no R2 (tenant e pastas legadas)."""


def key_belongs_to_tenant(key: str, tenant_id: int) -> bool:
    text = key.strip()
    if not text or ".." in text or text.startswith("/"):
        return False
    if text.startswith(f"{tenant_id}/"):
        return True
    # Chaves antigas de marcação/referência sem prefixo de tenant.
    return text.startswith("marcacoes/") or text.startswith("referencias/")
