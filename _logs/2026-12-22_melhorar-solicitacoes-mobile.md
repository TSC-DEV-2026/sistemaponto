# Log — visual da tela Solicitações no app

**Data:** 2026-12-22  
**Sessão:** melhoria visual

---

## ✅ O que foi feito

- Tela Solicitações refeita: título, filtros, cartões, avisos de lista vazia e de erro
- Filtros abrem a lista logo abaixo do campo, com cantos arredondados, sombra suave e ícones. Filtro ativo fica destacado, com total e "Limpar filtros"
- Cartão separado em blocos com ícone, rótulo e valor. Cada horário tem a própria etiqueta
- Abono, atestado e afastamento de algumas horas mostram o período do dia
- Aviso centralizado na home quando a pessoa não tem ficha de funcionário
- Botão central avisa na hora quando a pessoa não tem ficha
- Todas as telas logadas com carga inicial mostram a forma do conteúdo enquanto carregam, no lugar do círculo
- O app guarda na memória o que já carregou: ao voltar para uma aba, o conteúdo aparece na hora e atualiza por trás
- Consultas que rodavam em fila passaram a rodar ao mesmo tempo, e o Início parou de repetir consultas
- Apuração refeita: totais do mês até hoje, dias agrupados por semana e uma etiqueta com o resultado de cada dia
- Marcações agrupadas por dia, com ícone do tipo de registro. As que não valem mais ficam no mesmo dia, riscadas
- Nova solicitação, Avisos, Minha conta e Trocar senha refeitas no mesmo padrão de cartões e campos
- Calendário e relógio em português
- Nova solicitação em blocos, com campos claros, e só a seta de voltar na linha do título nas telas internas
- Seletor de horário de rolar, no meio da tela, no lugar do relógio de ponteiro
- Avisos em três tipos, iguais aos do site: Sucesso (verde), Aviso (laranja) e Erro (vermelho). Toda ação que grava mostra o resultado
- Botão de virar a câmera igual ao da câmera do celular, nas telas de rosto, selfie e QR
- Minha conta com cartão de perfil, linhas com ícone e apoio, e Sair separado em vermelho
- Trocar senha com os campos em cartões e as regras marcadas durante a digitação
- Preferências de aviso e "Marcar como lido" mudam e avisam na hora do toque, e gravam por trás. Se a gravação falhar, voltam e mostram o erro
- A escolha dos avisos que a pessoa recebe saiu de Avisos e foi para uma tela própria, aberta em Minha conta
- Botão de ligar e desligar com contorno e bolinha visíveis quando desligado, para não parecer bloqueado
- Cartão da solicitação com os horários e textos desde o começo da linha, e Cancelar solicitação com a mesma folga em cima e embaixo
- O botão voltar do celular e a seta das telas levam à tela anterior. Só no Início o voltar sai do app. Com o menu do avatar aberto, fecha o menu; nas telas de senha sem login, volta ao login
- Escolher organização em cartão com ícone, aviso quando não há nenhuma e botão Sair
- Câmeras de rosto, selfie e QR com voltar redondo, orientação curta, contorno de rosto e botão de foto igual ao do celular
- Ponto por QR em etapas, com a selfie na tela antes de registrar. Durante o envio não dá para sair da tela
- Cartão do funcionário no Início com ícone, rótulo e valor, e a situação em etiqueta
- Registrar ponto cobre a tela com "Registrando o ponto" enquanto envia, e sempre mostra o resultado

## 📁 Arquivos criados

- `mobile/lib/shared/widgets/select_field.dart` — campo de escolha com a lista abaixo do campo
- `mobile/lib/shared/widgets/notice_card.dart` — aviso centralizado
- `mobile/lib/features/app/presentation/widgets/request_card.dart` — cartão da solicitação
- `mobile/test/requests_widgets_test.dart` — testes do filtro e do cartão
- `mobile/lib/shared/widgets/skeleton.dart` — barras animadas de carregamento
- `mobile/lib/features/app/presentation/widgets/loading_views.dart` — forma de cada tela enquanto carrega
- `mobile/lib/features/app/data/screen_cache.dart`, `mobile/lib/features/app/data/screen_queries.dart`, `mobile/lib/features/app/providers/screen_cache_provider.dart` — memória das telas
- `mobile/test/screen_cache_test.dart` — testes da memória e da volta para Solicitações
- `mobile/lib/shared/widgets/surface_card.dart`, `tag_pill.dart`, `form_fields.dart`, `pager.dart` — cartão, etiqueta, campos e paginação comuns
- `mobile/lib/features/app/presentation/widgets/day_results.dart` — totais e dias da apuração
- `mobile/lib/features/app/presentation/widgets/punch_days.dart` — marcações por dia
- `mobile/test/day_results_test.dart` — testes da apuração e do agrupamento
- `mobile/lib/shared/widgets/time_wheel_dialog.dart` — seletor de horário
- `mobile/lib/shared/widgets/app_toast.dart` — avisos de sucesso, alerta e erro, no lugar de `punch_toast.dart`
- `mobile/lib/features/app/presentation/widgets/switch_camera_button.dart` — botão de virar a câmera
- `mobile/test/time_wheel_dialog_test.dart` — testes do seletor
- `mobile/test/new_request_navigation_test.dart` — testes da volta de Nova solicitação
- `mobile/test/change_password_test.dart` — testes das regras e do envio da senha
- `mobile/lib/features/app/presentation/screens/notice_preferences_screen.dart` — avisos que a pessoa recebe
- `mobile/test/notice_preferences_test.dart` — testes da troca imediata, da falha e dos toques seguidos
- `mobile/lib/features/app/providers/screen_trail_provider.dart` — caminho percorrido, usado pelo voltar
- `mobile/test/back_button_test.dart` — testes do botão voltar
- `mobile/lib/shared/widgets/action_row.dart` — linhas com ícone e botão Sair, usados em Minha conta e Escolher organização
- `mobile/lib/features/app/presentation/widgets/camera_overlay.dart` — voltar, orientação, contorno e botão de foto das câmeras
- `mobile/lib/features/app/presentation/widgets/qr_punch_review.dart` — etapas do ponto por QR
- `mobile/test/select_tenant_test.dart`, `mobile/test/punch_screens_test.dart` — testes dessas telas
- `mobile/test/home_loading_test.dart` — teste da carga da tela inicial
- `mobile/test/logout_test.dart` — teste da saída imediata
- `mobile/test/home_section_test.dart` — teste da aba inicial no login
- `mobile/test/punch_launcher_test.dart` — testes do aviso do botão central

## ✏️ Arquivos modificados

- `mobile/lib/features/app/presentation/screens/requests_screen.dart` — novo visual
- `mobile/lib/features/app/presentation/screens/home_screen.dart` — usa o aviso centralizado e não mostra o título enquanto carrega
- `mobile/lib/features/app/data/punch_launcher.dart` — usa a ficha já consultada e ignora toques repetidos durante a consulta
- `mobile/lib/features/app/providers/employee_provider.dart` — falha de rede sobe como erro
- `mobile/lib/features/auth/providers/auth_provider.dart`, `mobile/lib/features/auth/data/auth_service.dart`, `mobile/lib/data/network/dio_client.dart`, `mobile/lib/data/network/token_store.dart` — sair do aparelho na hora e encerrar a sessão no servidor por trás
- `mobile/lib/features/app/providers/home_section_provider.dart` — cada login começa no Início
- `mobile/lib/features/app/presentation/screens/notices_screen.dart`, `mobile/lib/features/app/presentation/screens/new_request_screen.dart` — carregamento novo e consultas em paralelo
- `mobile/lib/shared/widgets/employee_shell.dart` — sem a animação extra na troca de tela
- `mobile/lib/features/app/presentation/screens/account_screen.dart`, `change_password_screen.dart` — novo visual
- `mobile/lib/shared/widgets/secret_field.dart` — rótulo acima, cadeado e fundo claro
- `mobile/lib/features/app/data/format.dart` — dia da semana e mês por extenso
- `mobile/lib/app/app.dart` — idioma português
- `mobile/lib/core/theme/app_theme.dart` — cores `dangerText`, `successText` e `control`

## 🗑️ Arquivos removidos

- `mobile/lib/shared/widgets/screen_back_button.dart` — trocado pelo voltar redondo das câmeras

## 🔗 Dependências adicionadas

- —

## ⚠️ Decisões tomadas

- A folha inferior foi testada e descartada a pedido do dono. A lista abre colada no campo
- Contorno do campo e texto da situação escurecidos para melhorar o contraste
- Textos longos aparecem inteiros no cartão, porque ainda não há tela de detalhe
- A memória das telas não vai para o disco e é descartada ao sair ou trocar de organização
- Depois do Início, o app adianta apuração, marcações e solicitações uma vez por sessão
- A apuração esconde os dias que ainda não chegaram, e o dia de hoje não conta como falta nem débito
- O filtro de tipo saiu de Avisos: só filtrava as quatro preferências

## 🐛 Problemas encontrados e soluções

- A fonte de teste do Flutter é larga e estoura o botão em 320 px → o teste usa a largura do aparelho
- O botão central consultava a API a cada toque de quem não tem ficha → aproveita a consulta feita ao abrir o app
- O botão Nova solicitação carregava sem parar depois de voltar, porque esperava uma resposta que a seta e a barra de baixo não devolvem → o botão só abre a tela, e a seta fecha a tela de verdade

## 📌 Pendências / próximos passos

- Conferir a tela no aparelho com dados reais
- A primeira foto depois de ligar a API espera a carga do modelo de rosto, cerca de 18 s
- Confirmar antes de cancelar uma solicitação
- Tela de detalhe com o histórico da solicitação
