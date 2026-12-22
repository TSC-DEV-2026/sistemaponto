import logging
from contextlib import asynccontextmanager

from html import escape
from urllib.parse import quote

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, JSONResponse
from slowapi.errors import RateLimitExceeded
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.api.middleware import CsrfMiddleware, SecurityHeadersMiddleware
from app.api.openapi import install_docs_security
from app.api.routes import auth, clock_devices, memberships, meta, support, tenants, workforce
from app.core.config import settings
from app.core.exceptions import AppError
from app.core.limiter import limiter
from app.db.session import SessionLocal
from app.services.seed_service import seed_operator

logger = logging.getLogger("sistemaponto")


def configure_logging() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )


@asynccontextmanager
async def lifespan(app: FastAPI):
    configure_logging()
    if settings.is_production and settings.JWT_ACCEPT_HS256:
        logger.warning("JWT_ACCEPT_HS256=true em produção; desligar após a janela de migração EdDSA")
    db = SessionLocal()
    try:
        seed_operator(db)
    finally:
        db.close()
    yield


def create_app() -> FastAPI:
    docs = None if settings.is_production else "/docs"
    redoc = None if settings.is_production else "/redoc"
    openapi = None if settings.is_production else "/openapi.json"
    app = FastAPI(
        title="SistemaPonto",
        lifespan=lifespan,
        docs_url=docs,
        redoc_url=redoc,
        openapi_url=openapi,
        swagger_ui_parameters={"persistAuthorization": True},
    )
    app.state.limiter = limiter
    app.add_exception_handler(AppError, app_error_handler)
    app.add_exception_handler(RequestValidationError, validation_handler)
    app.add_exception_handler(RateLimitExceeded, rate_limit_handler)
    app.add_exception_handler(StarletteHTTPException, http_handler)
    app.add_exception_handler(Exception, unexpected_handler)
    app.add_middleware(CsrfMiddleware)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
        allow_headers=["Content-Type", "X-CSRF-Token", "X-Client", "Authorization", "X-Device-Id", "X-Device-Keys"],
    )
    app.include_router(auth.router, prefix="/api/v1")
    app.include_router(tenants.router, prefix="/api/v1")
    app.include_router(memberships.router, prefix="/api/v1")
    app.include_router(support.router, prefix="/api/v1")
    app.include_router(meta.router, prefix="/api/v1")
    for router in workforce.routers:
        app.include_router(router, prefix="/api/v1")
    app.include_router(clock_devices.devices, prefix="/api/v1")
    app.include_router(clock_devices.codes, prefix="/api/v1")
    install_docs_security(app)

    @app.get("/reset-password", include_in_schema=False)
    def open_mobile_reset(token: str = "") -> HTMLResponse:
        """Página do e-mail: Gmail só clica em http(s); daqui abre o app."""
        clean = token.strip()
        deep_base = settings.MOBILE_APP_DEEP_LINK.rstrip("/")
        target = (
            f"{deep_base}/reset-password?token={quote(clean, safe='')}"
            if clean
            else deep_base
        )
        safe_href = escape(target, quote=True)
        body = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1"/>
  <meta http-equiv="refresh" content="0;url={safe_href}"/>
  <title>Abrir SistemaPonto</title>
  <style>
    body {{ margin:0; font-family: Arial, Helvetica, sans-serif; background:#f5f7fa;
           color:#1a1a1a; display:flex; min-height:100vh; align-items:center; justify-content:center; }}
    .card {{ background:#fff; border-radius:12px; padding:32px 24px; max-width:420px;
             margin:24px; text-align:center; box-shadow:0 8px 24px rgba(0,0,0,.08); }}
    a.btn {{ display:inline-block; margin-top:20px; padding:14px 28px; background:#084d6e;
             color:#fff; text-decoration:none; border-radius:8px; font-weight:bold; font-size:16px; }}
    p {{ margin:0; line-height:1.5; }}
  </style>
</head>
<body>
  <div class="card">
    <p>Abrindo o app para definir sua nova senha…</p>
    <p style="margin-top:12px;font-size:14px;color:#667085;">Se nada acontecer, toque no botão.</p>
    <a class="btn" href="{safe_href}">Abrir o app</a>
  </div>
  <script>window.location.replace({target!r});</script>
</body>
</html>"""
        return HTMLResponse(content=body)

    return app


def app_error_handler(request: Request, exc: AppError) -> JSONResponse:
    error: dict = {"message": exc.message}
    if exc.people:
        error["people"] = exc.people
    return JSONResponse(
        status_code=exc.status_code,
        content={"data": None, "error": error},
    )


def validation_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
    return JSONResponse(
        status_code=400,
        content={"data": None, "error": {"message": "Dados inválidos"}},
    )


def rate_limit_handler(request: Request, exc: RateLimitExceeded) -> JSONResponse:
    return JSONResponse(
        status_code=429,
        content={"data": None, "error": {"message": "Muitas tentativas. Tente novamente em instantes."}},
    )


def http_handler(request: Request, exc: StarletteHTTPException) -> JSONResponse:
    message = exc.detail if isinstance(exc.detail, str) else "Erro"
    return JSONResponse(
        status_code=exc.status_code,
        content={"data": None, "error": {"message": message}},
    )


def unexpected_handler(request: Request, exc: Exception) -> JSONResponse:
    logger.exception("erro interno")
    message = "Erro interno" if settings.is_production else "Erro interno"
    return JSONResponse(
        status_code=500,
        content={"data": None, "error": {"message": message}},
    )


app = create_app()
