# Log — liberação do aparelho compartilhado

**Data:** 2026-12-22  
**Sessão:** correção de bug e visual de todas as telas do `mobile2`

---

## ✅ O que foi feito

- A API deixou de recusar o aparelho com "CSRF inválido"
- A tela de liberação ganhou o visual da entrada do app do funcionário
- O código aparece em grupos de três, como no site
- Código incompleto ou com letra que o site não usa é avisado antes do envio
- Erros da tela saem no aviso, não mais em texto vermelho
- Registrar ponto com relógio, data e um cartão para cada jeito de registrar
- Câmeras, leitura do QR Code, conferência da selfie e avisos iguais aos do app do funcionário
- Barra de baixo em cápsula e marca clara no topo, no lugar da faixa escura

## 📁 Arquivos criados

- `mobile2/lib/core/utils/release_code.dart` — formato e conferência do código
- `mobile2/lib/features/device/presentation/widgets/release_code_field.dart` — campo do código
- `mobile2/lib/features/device/presentation/widgets/device_id_tile.dart` — identificador com botão de copiar
- `mobile2/lib/shared/widgets/brand_backdrop.dart` — fundo igual ao do app do funcionário
- `mobile2/test/setup_screen_test.dart` — testes do código e da tela
- `mobile2/test/device_screens_test.dart` — testes do início, relógio, conferência do QR Code e aviso
- `mobile2/lib/features/device/presentation/widgets/live_clock.dart` — hora e data do aparelho
- `mobile2/lib/features/device/presentation/widgets/punch_option.dart` — cartão de cada jeito de registrar
- `mobile2/lib/features/device/presentation/widgets/camera_overlay.dart` — voltar, orientação e contorno do rosto
- `mobile2/lib/features/device/presentation/widgets/switch_camera_button.dart` — virar a câmera
- `mobile2/lib/features/device/presentation/widgets/qr_punch_review.dart` — conferência do QR Code e da selfie
- `mobile2/lib/shared/widgets/device_nav_bar.dart` — barra de baixo
- `mobile2/lib/shared/widgets/surface_card.dart` e `busy_button.dart` — cartão e botão com espera

## ✏️ Arquivos modificados

- `backend/app/api/middleware.py` — três chamadas do aparelho ficam fora do CSRF
- `backend/tests/test_csrf.py` — testes do aparelho e do que continua protegido
- `mobile2/lib/features/device/presentation/screens/setup_screen.dart` — visual novo e avisos
- `mobile2/lib/features/device/providers/device_provider.dart` — recarrega o estado mesmo se a carga após a liberação falhar
- `mobile2/lib/shared/widgets/brand_mark.dart` — marca para fundo claro, no lugar da faixa escura
- `mobile2/lib/features/device/presentation/screens/` — início, abertura, rosto, selfie e QR Code no visual novo
- `mobile2/lib/features/device/presentation/widgets/qr_fit_scanner.dart` — botão de virar a câmera no padrão
- `mobile2/lib/shared/widgets/device_shell.dart` e `punch_toast.dart` — casca e avisos novos
- `mobile2/lib/core/theme/app_theme.dart` — cores dos avisos e botão desligado claro
- `mobile2/lib/app/app.dart` — sem a faixa DEBUG

## 🗑️ Arquivos removidos

- `mobile2/lib/shared/widgets/screen_back_button.dart` — trocado pela seta das telas novas

## 🔗 Dependências adicionadas

- —

## ⚠️ Decisões tomadas

- A isenção vale só para `X-Client: device` em `POST /clock-devices`, `/face-punches` e `/qr-punches`. Essas rotas não leem cookie: usam o código de uso único ou as chaves do aparelho. O resto continua exigindo CSRF
- O código é conferido no aparelho porque cinco recusas em 10 minutos bloqueiam novas tentativas

## 🐛 Problemas encontrados e soluções

- O CSRF só isentava `X-Client: mobile`, e o `mobile2` usa `device` → regra própria para as chamadas do aparelho
- A barra de carregamento ficava presa ao trocar de aba durante a carga → ela sempre para no fim
- Falha inesperada no ponto por QR Code deixava a tela travada → volta ao início com aviso
- Fundo branco ao trocar de aba, pintado pela animação padrão do Android → telas do `router.dart` trocam sem animação
- O uvicorn não recarregou a mudança sozinho → API do Ponto reiniciada

## 📌 Pendências / próximos passos

- Registrar ponto por rosto e por QR Code no aparelho, com as telas novas
