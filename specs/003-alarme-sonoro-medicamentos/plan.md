# Implementation Plan: Alarme sonoro de medicamentos

**Branch**: `003-alarme-sonoro-medicamentos` | **Date**: 2026-10-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/003-alarme-sonoro-medicamentos/spec.md`

## Summary

Agendamento de alarmes audíveis no horário de cada dose ativa do dia, com notificação com ações ("Tomei", "Adiar 15 min" — adiamento sem limite), ciclo de re-toque (toca ~60s, re-toca a cada ~5 min) quando ignorado, tela de alarme em tela cheia quando o app está em primeiro plano e configuração de som (seleção, prévia, liga/desliga) persistida localmente. Duas rotas de disparo: o sistema operacional (`flutter_local_notifications`, cobre app fechado/segundo plano) e um caminho in-app com Timer (cobre app em primeiro plano com a tela dedicada).

## Technical Context

**Language/Version**: Dart SDK ^3.13.1 (Flutter) — já padronizado no projeto

**Primary Dependencies**: `flutter_local_notifications` ^22.3.1 (já no pubspec), `timezone` (a adicionar; exigido por `zonedSchedule`), `audioplayers` (a adicionar; som do caminho in-app e prévia nas configurações), `flutter_bloc`/`bloc`/`equatable` (padrão do projeto)

**Storage**: SQLite via `sqflite` — nova tabela `alarme_config` (linha única: som selecionado, alarme sonoro ativado/desativado), migração v4→v5 idempotente conforme Princípio V

**Testing**: `flutter_test` + `bloc_test` + `sqflite_common_ffi` (padrão do projeto; motor de agendamento puro testável em unitário)

**Target Platform**: Android/iOS (alvo primário); desktop/web recebem apenas o caminho in-app (tela de alarme + Timer); o serviço de notificações nativas fica inativo nessas plataformas (stub)

**Project Type**: mobile app

**Performance Goals**: disparo na janela de tolerância ≤2 min do horário (SC-002); interação com notificação interrompe o som em <3s (SC-003); agenda de alarmes reflete mudanças sem reiniciar o app (SC-004)

**Constraints**: operação 100% offline (Princípio I); textos acolhedores em pt-BR (FR-012); Android exige permissões de notificação + alarme exato tratadas educadamente (FR-011); OEMs agressivos (Xiaomi/Huawei) podem atrasar alarmes — mitigação documentada em research.md; cadeia de re-toque em fundo é pré-agendada e **limitada** (ver R4), o caminho in-app cumpre o ciclo sem limite

**Scale/Scope**: 1 usuário local, dezenas de alarmes por dia; escopo: 1 serviço core, 1 motor puro, 1 tela de alarme, 1 página de configuração, 1 bloco, 1 migração

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Princípio | Avaliação | Evidência |
|-----------------|-----------|-----------|
| I. Offline-First / Privacidade | PASS | nenhuma chamada de rede; config e agenda apenas em SQLite local |
| II. UX Empática / Segurança do paciente | PASS | sons gentis selecionáveis, textos acolhedores (FR-012), adiamento sempre disponível, sem tom de cobrança |
| III. Arquitetura feature-first (BLoC + Repository) | PASS | nova feature `lib/features/alarme/` com bloc, repository abstrato + implementação SQLite; widgets sem regras de domínio |
| IV. Testes automatizados | PASS (planejado) | unit para o motor de agendamento, `bloc_test` para o bloco, testes de migração v4→v5 em FFI, widget tests da tela de alarme/configuração |
| V. Migrações seguras / integridade | PASS (planejado) | migração v4→v5 idempotente (nova tabela), testada em `app_database_migration_test.dart`; nada destrutivo |

Nenhuma violação a justificar.

## Project Structure

### Documentation (this feature)

```text
specs/003-alarme-sonoro-medicamentos/
├── plan.md              # Este arquivo
├── research.md          # Fase 0
├── data-model.md        # Fase 1
├── quickstart.md        # Fase 1
├── contracts/
│   └── alarme-contract.md   # Contratos dos serviços/componentes da feature
├── checklists/
│   └── requirements.md      # Checklist de qualidade da spec
└── tasks.md             # Fase 2 (/speckit-tasks) — não criado aqui
```

### Source Code (repository root)

```text
lib/
├── core/services/
│   └── notification_service.dart      # wrapper sobre flutter_local_notifications:
│                                      #   init, permissões, agendar/cancelar/reagendar
├── features/alarme/
│   ├── bloc/
│   │   ├── alarme_config_bloc.dart    # eventos de leitura/escrita da config de alarme
│   │   └── alarme_config_state.dart
│   ├── domain/
│   │   └── alarme_calculator.dart     # motor puro: próximos disparos (data, horario,
│   │                                  #   medicamentos agrupados) a partir da agenda ativa
│   ├── models/
│   │   └── alarme_config.dart         # entidade: som selecionado, habilitado
│   ├── repositories/
│   │   ├── alarme_config_repository.dart
│   │   └── alarme_config_repository_sqflite.dart
│   └── views/
│       ├── alarme_page.dart           # tela em tela cheia (FR-015) com "Tomei"/"Adiar 15 min"
│       └── alarme_config_page.dart    # seletor de som, prévia, liga/desliga (FR-005/006)
├── features/doses/bloc/doses_bloc.dart  # hook pós-atualização → reagendar alarmes do dia
├── main.dart                            # init do NotificationService + reagendar no app start
assets/sounds/                           # 3 sons gentis embutidos (WAV gerado por script)
android/app/src/main/AndroidManifest.xml # RECEIVE_BOOT_COMPLETED/SCHEDULE_EXACT_ALARM,
                                         # receivers do plugin, POST_NOTIFICATIONS
```

**Structure Decision**: single-project Flutter app. Feature em `lib/features/alarme/` (Princípio III), serviço core isolado em `lib/core/services/`, hook de reagendamento acoplado ao `doses_bloc` (única fonte de verdade da agenda) e nada de lógica de agendamento em widgets.

## Complexity Tracking

Nenhum desvio de constituição a justificar.
