# Log — marca SistemaPonto

**Data:** 2026-12-07  
**Sessão:** ajuste visual

---

## ✅ O que foi feito

- Marca visível passa de `sistemaponto` / `sistemaponto` para **SistemaPonto**, com o mesmo destaque de duas cores (Sistema + Ponto)
- Site: sidebar, tela de login, título do HTML e título de página padrão
- App: banner da marca, título do MaterialApp, rótulo do Android, nome de exibição no iOS, título web e títulos das janelas Windows/Linux
- Pasta do repositório, GitHub, package IDs, chaves de storage e nomes técnicos do Flutter permanecem `sistemaponto`

## ✏️ Arquivos modificados

- `frontend/src/components/layouts/AppShell.tsx`
- `frontend/src/components/auth-screen.tsx`
- `frontend/src/page-headings.ts`
- `frontend/index.html`
- `mobile/lib/shared/widgets/brand_mark.dart`
- `mobile/lib/app/app.dart`
- `mobile/lib/core/theme/app_theme.dart`
- `mobile/android/.../AndroidManifest.xml`
- `mobile/ios/Runner/Info.plist`
- `mobile/web/manifest.json`, `mobile/web/index.html`
- `mobile/windows/runner/main.cpp`, `Runner.rc`
- `mobile/linux/runner/my_application.cc`
- `backend/main.py` — título do OpenAPI/Swagger

## ⚠️ Pontos de atenção

- Se a marca legal for **SistemaPontoRep**, o texto de logo pode ser ajustado num PR seguinte
- Bundle ID e `applicationId` não mudaram (atualizar isso quebraria instalação existente)

## 🧪 Verificação

- Conferir sidebar e login no site após o merge
- Conferir o nome sob o ícone do app no Android/iOS após novo build
