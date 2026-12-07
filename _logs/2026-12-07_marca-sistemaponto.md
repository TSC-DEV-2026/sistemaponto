# Log — marca SistemaPonto / SistemaPontoRep

**Data:** 2026-12-07  
**Sessão:** ajuste visual

---

## ✅ O que foi feito

- Onde a marca visível era `sistemaponto`, passou a **SistemaPonto** (Sistema + Ponto)
- Onde a marca visível era `sistemapontorep`, passou a **SistemaPontoRep** (Sistema + Ponto + Rep)
- Site: sidebar, login, título do HTML e título de página padrão
- App do funcionário (`mobile`): banner, título, Android, iOS, web, Windows e Linux
- App do relógio (`mobile2`): banner com Rep dourado, título, Android, iOS, web, Windows e Linux
- Swagger da API usa o título SistemaPonto
- Pasta, GitHub, package IDs, chaves de storage e nomes técnicos do Flutter permanecem iguais

## ✏️ Arquivos modificados

- `frontend/src/components/layouts/AppShell.tsx`
- `frontend/src/components/auth-screen.tsx`
- `frontend/src/page-headings.ts`
- `frontend/index.html`
- `backend/main.py`
- `mobile/lib/shared/widgets/brand_mark.dart`
- `mobile/lib/app/app.dart`
- `mobile/lib/core/theme/app_theme.dart`
- `mobile/android/.../AndroidManifest.xml`
- `mobile/ios/Runner/Info.plist`
- `mobile/web/manifest.json`, `mobile/web/index.html`
- `mobile/windows/runner/main.cpp`, `Runner.rc`
- `mobile/linux/runner/my_application.cc`
- `mobile/pubspec.yaml` (description)
- `mobile2/lib/shared/widgets/brand_mark.dart`
- `mobile2/lib/app/app.dart`
- `mobile2/lib/core/theme/app_theme.dart`
- `mobile2/android/.../AndroidManifest.xml`
- `mobile2/ios/Runner/Info.plist`
- `mobile2/web/manifest.json`, `mobile2/web/index.html`
- `mobile2/windows/runner/main.cpp`, `Runner.rc`
- `mobile2/linux/runner/my_application.cc`
- `mobile2/pubspec.yaml` (description)

## ⚠️ Pontos de atenção

- Bundle ID, `applicationId`, nomes de pacote Flutter e chaves internas não mudaram

## 🧪 Verificação

- Site: sidebar e login mostram SistemaPonto
- App funcionário: nome sob o ícone e banner = SistemaPonto
- App relógio: nome sob o ícone e banner = SistemaPontoRep (Rep dourado)
