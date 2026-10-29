---

description: "Task list template for feature implementation"
---

# Tasks: Alarme sonoro de medicamentos

**Input**: Design documents from `/specs/003-alarme-sonoro-medicamentos/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/alarme-contract.md, quickstart.md

**Tests**: inclusos por exigência do Princípio IV da constituição (todo requisito entra com testes automatizados). Cada story traz seus testes primeiro, verificados como falhando antes da implementação.

**Organization**: Tasks agrupadas por user story para implementação e teste independentes.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Pode rodar em paralelo (arquivos diferentes, sem dependências)
- **[Story]**: User story dona da task (US1, US2, US3)
- Caminhos exatos de arquivo em toda task

## Path Conventions

Single-project Flutter: `lib/` (código), `test/` (espelho de `lib/`), `android/`, `assets/`, `scripts/`.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependências, assets e base das novidades da stack

- [X] T001 Adicionar `timezone` e `audioplayers` às dependencies do pubspec.yaml e declarar a pasta `assets/sounds/` na seção flutter→assets
- [X] T002 [P] Criar `scripts/gerar_sons.py` gerando os 3 sons gentis embutidos (onda senoidal com envelope suave, ~2 s, nomes `padrao`, `suave`, `sino`) em `assets/sounds/` e rodar o script; os WAVs entram no repositório

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Modelo, persistência da config e esqueleto do serviço de notificações — blocantes para todas as stories

- [X] T003 [P] Criar entidade `AlarmeConfig` (Equatable: `som` TEXT default "padrao", `habilitado` default ativo) em lib/features/alarme/models/alarme_config.dart conforme data-model.md
- [X] T004 Migração v4→v5: criar tabela `alarme_config` (linha única id=1, campos `som`/`habilitado` com defaults) idempotente em lib/core/database/app_database.dart; adicionar teste de upgrade v4→v5 e defaults em test/core/database/app_database_migration_test.dart (sqflite_common_ffi)
- [X] T005 Criar `AlarmeConfigRepository` (interface) e `AlarmeConfigRepositorySqflite` (carregar/salvar) em lib/features/alarme/repositories/alarme_config_repository.dart e ..._sqflite.dart; testes de leitura/salvamento com FFI em test/features/alarme/repositories/alarme_config_repository_sqflite_test.dart
- [X] T006 Criar `NotificationService` (esqueleto) em lib/core/services/notification_service.dart: `init()` idempotente (plugin + timezone + canal `alarme_doses` com `AudioAttributesUsage.alarm` e som do canal), `garantirPermisssoes()` (POST_NOTIFICATIONS runtime no Android 33+; `requestExactAlarmsPermission()`; fallback `inexactAllowWhileIdle` quando negada — FR-011); permitir injetar o plugin (fake) para testes
- [X] T007 [P] Configurar android/app/src/main/AndroidManifest.xml: permissões POST_NOTIFICATIONS, VIBRATE, RECEIVE_BOOT_COMPLETED, SCHEDULE_EXACT_ALARM e os receivers `ScheduledNotificationReceiver` + `ScheduledNotificationBootReceiver` do plugin (reagendamento pós-reboot — FR-007, research R2)

**Checkpoint**: Fundação pronta — motor de alarmes e stories podem começar.

---

## Phase 3: User Story 1 - Alarme toca no horário de cada dose (Priority: P1) 🎯 MVP

**Goal**: Toda dose ativa do dia dispara alarme audível no horário agendado (app fechado, segundo plano e primeiro plano), reagendada a cada mudança de agenda.

**Independent Test**: Cadastrar medicamento ativo com horário ~3 min à frente → alarme toca ±2 min (SC-002) com notificação; com app aberto, tela de alarme em tela cheia substitui a notificação (FR-015); ignorado, re-toque a cada ~5 min (60 s som).

### Tests for User Story 1

> Escrever primeiro; validar que falham antes da implementação.

- [X] T008 [P] [US1] Testes unitários falhantes de `AlarmeCalculator` (dose ativa hoje gera disparo; medicamento fora do período/tempo de tratamento excluído; tomada/pulada excluída; agrupamento de mesmo horário em 1 disparo; horário passado marca noPassado; cadeia background de 12 rodadas a +5 min) em test/features/alarme/domain/alarme_calculator_test.dart
- [X] T009 [P] [US1] Testes falhantes de `NotificationService.reagendarDia/cancelarCadeia/reagendarPosAdiamento` com fake do plugin (payload JSON `{data, horario, medicamentoIds}` correto; ids de cadeia consistentes; cancelamento remove toda cadeia; timeoutAfter 60 s) em test/core/services/notification_service_test.dart

### Implementation for User Story 1

- [X] T010 [US1] Implementar `AlarmeCalculator.disparosDoDia` + `proximosReToques` (puro, conforme contracts/alarme-contract.md) em lib/features/alarme/domain/alarme_calculator.dart, reusando Medicamento.estaAtivoNaData e registros existentes, até os testes T008 passarem
- [X] T011 [US1] Implementar `reagendarDia` (zonedSchedule exato `exactAllowWhileIdle`, cadeia pré-agendada limitada a 12 rodadas — research R3), `cancelarCadeia` e `reagendarPosAdiamento` em lib/core/services/notification_service.dart, até os testes T009 passarem
- [X] T012 [US1] Ativar `NotificationService` no boot do app em lib/main.dart: `init()` + `garantirPermissoes()` na primeira agenda + `reagendarDia(AlarmeCalculator)` ao abrir (cobre "horário já passado não re-toca")
- [X] T013 [US1] Hooks de reagendamento: no bloc de medicamentos (lib/features/medicamentos/bloc/*.dart) chamar `reagendarDia` após criar/editar/excluir/desativar medicamento (FR-002); no bloc de doses (lib/features/doses/bloc/doses_bloc.dart) chamar `cancelarCadeia` ao marcar tomada/pulada (FR-010) e `reagendarDia` ao criar/remover dose extra
- [X] T014 [P] [US1] Criar página de alarme `/alarme` (tela em tela cheia: grupo horário + medicamentos + ações "Tomei"/"Adiar 15 min") em lib/features/alarme/views/alarme_page.dart e registrar a rota no roteador do app; ciclo in-app: Timer 60 s de som + re-toque +5 min **sem limite** (FR-014/015) com `audioplayers`
- [X] T015 [US1] Widget test da lib/features/alarme/views/alarme_page.dart (render medicamento/hora, botão "Tomei" dispara evento de registro, "Adiar 15 min" reagenda, som para na ação) em test/features/alarme/views/alarme_page_test.dart
- [X] T016 [US1] Caminho in-app: serviço Timer em lib/core/services/alarme_inapp_service.dart que, com o app aberto, detecta o disparo do `AlarmeCalculator`, empurra a rota `/alarme`, controla o ciclo (toca/silencia/re-toque) e cede à ação do usuário; unit test com Timer fake em test/core/services/alarme_inapp_service_test.dart

**Checkpoint**: US1 completa e testável isoladamente — alarme toca com app fechado/aberto, reagendas corretas.

---

## Phase 4: User Story 2 - Silenciar/adiar o alarme no toque (Priority: P2)

**Goal**: Notificação com ações "Tomei"/"Adiar 15 min" que param o som imediatamente (repetível, sem limite) e registram/reagem à dose.

**Independent Test**: Dose minutos à frente em background → tocar "Adiar 15 min": som termina <3 s e re-toque em +15 min; tocar "Tomei": dose registrada, sem novos alarmes; abrir app pela notificação → tela Hoje.

### Tests for User Story 2

- [X] T017 [P] [US2] Testes unitários falhantes do roteador de ações da notificação (payload `"tomei"` → evento de registro de dose; `"adiar"` → reagendarPosAdiamento +15 min e cancela cadeia atual; toque na notificação → cancela som e navega à tela Hoje) em test/core/services/notificacao_acoes_router_test.dart

### Implementation for User Story 2

- [X] T018 [US2] Implementar roteador de ações (`NotificacaoAcoesRouter`) ligado ao `onDidReceiveNotificationResponse` em lib/core/services/notification_service.dart: cancelar som/notificação imediatamente ao tocar qualquer coisa (FR-004), rotear "Tomei" para registro de dose no `DoseRepository`/`DosesBloc` seguindo o padrão anti-dose-dupla existente e "Adiar 15 min" para `reagendarPosAdiamento` (repetível, sem limite — FR-003)
- [X] T019 [US2] Abrir o app pela notificação na tela Hoje com destaque da dose (payload → rota Hoje; navegação existente) em lib/core/services/notification_service.dart e ajustes mínimos na lib/features/doses/doses_page.dart para destacar a dose do payload quando a tela é aberta pelo alarme
- [X] T020 [US2] Testes de integração dos fluxos de ação com fake plugin: registrar via notificação, adiar 2 seguidas (2ª rodada ainda oferece "Adiar" — repetição sem limite) acrescentados a test/core/services/notificacao_acoes_router_test.dart

**Checkpoint**: US1+US2 funcionam isoladamente (checkout manual: cenário 2 do quickstart).

---

## Phase 5: User Story 3 - Som e configurações controláveis (Priority: P3)

**Goal**: Configuração de alarme (ligar/desligar som, escolher som, prévia) persistida localmente e lida pelo agendamento.

**Independent Test**: Abrir `/alarme/config` → tocar "Testar" (prévia sem agendar), trocar de som → próximo disparo usa o som novo; desligar o alarme → próxima dose apenas notificação sem som (FR-005/006).

### Tests for User Story 3

- [X] T021 [P] [US3] Testes do `AlarmeConfigBloc` (carregar defaults; salvar toggle; salvar som; erro persistente degrada sem crash) em bloc_test em test/features/alarme/bloc/alarme_config_bloc_test.dart
- [X] T022 [P] [US3] Widget tests da config: prévia não agenda nada, troca de som/habilitado persistem, textos pt-BR acolhedores em test/features/alarme/views/alarme_config_page_test.dart

### Implementation for User Story 3

- [X] T023 [P] [US3] Criar `AlarmeConfigBloc` (eventos CarregarConfig/AlternarSom/AlterarSom via `AlarmeConfigRepository`) em lib/features/alarme/bloc/alarme_config_bloc.dart e alarme_config_state.dart, até T021 passar
- [X] T024 [US3] Criar lib/features/alarme/views/alarme_config_page.dart (seletor entre os 3 sons, botão de prévia via `audioplayers` sem agendar, interruptor de alarme sonoro com padrão ligado) e rota `/alarme/config` + entrada no menu de configurações existente; integrar config ao agendamento (US1): `reagendarDia` lê som/habilitado do repositório

**Checkpoint**: Todas as stories funcionam independentes; executar quickstart.md no device.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Lint, documentação e validação ponta-a-ponta

- [X] T025 [P] Atualizar docs/pendencias-mvp.md: marcar 2.1 (notificações locais + ações) como entregue por esta feature 003-alarme-sonoro-medicamentos, citando research R2/R8 para as permissões de Android
- [~] T026 `flutter analyze` (0 issues) + `flutter test` (verde, 120 testes) ✅; nota registrada ao fim de quickstart.md. Cenários em device físico Android (incluindo reboot) **pendem validação manual** — exigem smartphone real.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: sem dependências — imediato.
- **Foundational (Phase 2)**: depende do Setup; **bloqueia todas as stories**.
- **US1 (Phase 3) → US2 (Phase 4) → US3 (Phase 5)**: sequência recomendada (US2 e US3 usam o serviço/calculator criados na US1).
- **Polish (Phase 6)**: depende de US1–US3 completas.

### User Story Dependencies

- **US1**: começa após Phase 2 (necessita T003–T007).
- **US2**: depende de US1 (serviço de notificações e rota Hoje já existentes).
- **US3**: depende de US1 (`reagendarDia` consome a config do repositório); pode ser desenvolvida em paralelo com US2 — os arquivos não se sobrepõem.

### Within Each User Story

- Testes falhantes primeiro → modelo puro → serviço → wiring/integração → widget/UI.
- Cada checkpoint Permite validação manual independente antes de seguir.

### Parallel Opportunities

- T002, T003, T007 (Setup/Foundational) rodam em paralelo entre si.
- T008+T009 (testes falhantes da US1) rodar juntos; T014 enquanto T010/T011 avançam (arquivos distintos).
- T017 (US2) e T021/T022 (US3) podem ser redigidos em paralelo com o fim da US1.

---

## Implementation Strategy

### MVP First (User Story 1 only)

1. Phase 1+2: setup + fundação.
2. Phase 3 (US1): alarme audível offline (maior risco de saúde).
3. **STOP and VALIDATE** com os cenários 1 e 3 do quickstart em device.

### Incremental Delivery

1. Base: setup → foundation → US1 (alarme no horário, reagendas corretas).
2. +US2: ações de notificação (uso no dia a dia).
3. +US3: personalização de som (conforto/autonomia).
4. Cada story adiciona valor sem quebrar as anteriores; commit após cada task ou grupo coeso.

---

## Notes

- [P] = arquivos diferentes, sem dependência pendente.
- Linguagem acolhedora (FR-012) em TODOS os textos novos (notificações, tela de alarme, config), sempre pt-BR.
- Implementar testes falhantes antes do código de cada story; commit por checkpoint.
- Não usar `USE_EXACT_ALARM` (rejeitado em research R8); fallback `inexactAllowWhileIdle` quando a permissão exata for negada, com aviso educado ao usuário.
