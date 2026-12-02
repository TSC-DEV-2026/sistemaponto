# Endurecimento da autenticação (Ponto 24)

## O que mudou

- JWT com `PyJWT[crypto]`, emissão EdDSA e janela HS256; tabela `sessions` + `sid`
- Logout por aparelho vs `logout-all`; change-password continua kill global local
- DPoP obrigatório no login/refresh com `X-Client: mobile`; app gera ES256 e proof
- CSRF rotativo no site; rate limit por CPF/e-mail; `no-store` nas respostas de auth
- COOP no nginx; UI Sair / Sair de todos no site e no mobile
- Logs estruturados + `auth_abuse_alert` CRITICAL

## Deploy

1. Código que aceita EdDSA + HS256
2. PEMs Ed25519 no `.env` de produção antes do rebuild
3. Migrar `0037_sessions`; depois ~30 dias desligar `JWT_ACCEPT_HS256`

## Testes

`backend/.venv/Scripts/python.exe -m pytest tests/test_auth_service.py tests/test_dpop.py tests/test_csrf.py`
