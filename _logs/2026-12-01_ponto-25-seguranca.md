# Ponto 25 — segurança residual

## Entregue

- Links do site: `safeHref` (só http(s)/path) + `noopener noreferrer` em `DocumentLink` e foto de referência
- CSP: `frame-src`/`worker-src` `'none'`; Auther sem `style-src 'unsafe-inline'`
- R2: `ContentDisposition` no put e no presign; presign recusa chave fora do tenant (com pastas legadas `marcacoes/` e `referencias/`)
- Testes IDOR: funcionário e marcação de outro tenant → 404
- `mobile2` passa a enviar `X-Client: device` (sem DPoP / sessão de pessoa)
- Aviso no boot se `JWT_ACCEPT_HS256=true` em produção (janela ainda aberta de propósito)

## Fora desta entrega

- Desligar HS256 nos `.env` de produção (aguardar ~30 dias / confirmação)
- MFA, DPoP em toda request, Redis
