# Log — sessão e cookies

**Data:** 2026-11-30  
**Sessão:** endurecimento da sessão e renovação única no app

---

## ✅ O que foi feito

- Cada request compara o `auth_version` do access com a pessoa e exige um refresh vivo.
- Refresh já revogado, reapresentado depois de 15 segundos, revoga a família.
- Cookies passaram a `n7k`, `p3m` e `q9c`, com prefixo `__Host-`/`__Secure-` em HTTPS.
- O HTML do site ganhou Content-Security-Policy.
- O app faz um único refresh quando várias chamadas recebem 401 juntas.

## 📁 Arquivos criados

- `backend/alembic/versions/0036_refresh_revoked_at.py` — instante em que o refresh foi revogado
- `backend/app/core/session_guard.py` — cache de `auth_version` e exigência de refresh vivo
- `_logs/2026-11-30_sessao-e-cookies.md`

## ✏️ Arquivos modificados

- `backend/app/core/security.py` — nomes dos cookies e folga de reuso
- `backend/app/api/cookies.py` — prazo, SameSite e limpeza dos nomes antigos
- `backend/app/api/middleware.py` — lê o cookie de CSRF pelo nome novo
- `backend/app/api/dependencies/auth.py` — recusa access vencido na sessão
- `backend/app/api/routes/auth.py` — descreve o fim do access antigo
- `backend/app/api/transport.py` — lê o refresh pelo nome novo
- `backend/app/models/refresh_token.py` — coluna `revoked_at`
- `backend/app/repositories/refresh_token_repository.py` — grava `revoked_at` e confere refresh vivo
- `backend/app/services/auth_service.py` — trata refresh reapresentado e esquece o cache na troca de senha
- `backend/tests/fakes.py` — acompanha `revoked_at`
- `backend/tests/test_auth_service.py` — cobre a folga e a revogação da família
- `frontend/src/services/api.ts` — lê `q9c` ou `__Host-q9c`
- `frontend/nginx.conf` — política de conteúdo no HTML, inclusive foto do R2
- `mobile/lib/data/network/dio_client.dart` — várias respostas 401 compartilham um único refresh

## 🗑️ Arquivos removidos

- —

## 🔗 Dependências adicionadas

- —

## ⚠️ Decisões tomadas

- Em HTTP local os cookies ficam sem prefixo.
- O access usa `SameSite=Lax`. O refresh usa `SameSite=Strict` e path `/api/v1/auth`.
- O JSON do app continua com `access_token` e `refresh_token`.
- O `mobile2` não muda: ele não guarda access nem refresh de pessoa.
- Sem cache e com o autenticador fora, a request é recusada.

## 🐛 Problemas encontrados e soluções

- Depois de 15 minutos o app pedia login de novo. Várias chamadas renovavam o mesmo refresh; a segunda falha apagava a sessão. A renovação passou a ser uma só.

## 📌 Pendências / próximos passos

- Publicar a imagem, rodar a migração e gerar um APK novo quando o merge for aceito. Quem já estava logado no site entra de novo.
