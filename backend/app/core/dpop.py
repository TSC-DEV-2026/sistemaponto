"""Validação mínima de DPoP (RFC 9449) para login e refresh mobile."""

from __future__ import annotations

import hashlib
import json
from base64 import urlsafe_b64encode
from time import time
from urllib.parse import urlparse

import jwt
from jwt import PyJWK

from app.core.auth_events import log_dpop_rejected
from app.core.exceptions import AppError


def _b64url(raw: bytes) -> str:
    return urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")


def jwk_thumbprint(jwk: dict) -> str:
    required = {"crv": jwk["crv"], "kty": jwk["kty"], "x": jwk["x"], "y": jwk["y"]}
    digest = hashlib.sha256(json.dumps(required, separators=(",", ":"), sort_keys=True).encode("utf-8")).digest()
    return _b64url(digest)


def require_dpop(*, proof: str | None, method: str, url: str, access_token: str | None = None) -> str:
    if not proof:
        log_dpop_rejected(reason="missing")
        raise AppError(401, "DPoP obrigatório")
    try:
        header = jwt.get_unverified_header(proof)
        jwk = header.get("jwk")
        if not isinstance(jwk, dict) or header.get("alg") not in {"ES256", "ES384", "ES512"}:
            raise ValueError("jwk")
        key = PyJWK.from_dict(jwk).key
        claims = jwt.decode(
            proof,
            key=key,
            algorithms=[header["alg"]],
            options={"require": ["iat", "jti", "htm", "htu"]},
        )
    except Exception:
        log_dpop_rejected(reason="invalid_proof")
        raise AppError(401, "DPoP inválido") from None
    if str(claims.get("htm", "")).upper() != method.upper():
        log_dpop_rejected(reason="htm")
        raise AppError(401, "DPoP inválido")
    claimed = str(claims.get("htu") or "")
    path = urlparse(url).path.rstrip("/")
    claimed_path = urlparse(claimed).path.rstrip("/")
    if claimed != url and claimed_path != path:
        log_dpop_rejected(reason="htu")
        raise AppError(401, "DPoP inválido")
    iat = int(claims["iat"])
    if abs(int(time()) - iat) > 120:
        log_dpop_rejected(reason="iat")
        raise AppError(401, "DPoP inválido")
    if access_token:
        ath = _b64url(hashlib.sha256(access_token.encode("ascii")).digest())
        if claims.get("ath") != ath:
            log_dpop_rejected(reason="ath")
            raise AppError(401, "DPoP inválido")
    return jwk_thumbprint(jwk)
