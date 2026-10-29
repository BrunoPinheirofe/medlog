# Quickstart: Alarme sonoro de medicamentos

Feature: 003-alarme-sonoro-medicamentos | Validações de ponta-a-ponta

## Pré-requisitos

- Flutter SDK ^3.13.1; device/emulador Android ou iOS (para notificações do SO).
- Dependências: `flutter pub get` (novas: `timezone`, `audioplayers`).
- Sons gerados em `assets/sounds/` (script Python conforme tasks.md; 3 WAVs).
- `flutter analyze` sem erros; `flutter test` passando (contract: navegação à migration test em `test/core/database/app_database_migration_test.dart`).

## Cenário 1 — Alarme toca no horário no app fechado (P1 / FR-001)

1. Cadastrar medicamento ativo com dose em horário ~3 min à frente.
2. Fechar o app (swipe-up / matar processo).
3. Aguardar o horário — **esperado**: alarme audível + notificação "Hora do seu medicamento X" com som em loop (canal alarme Android); som cai após ~60 s (`timeoutAfter`), notification re-touch em +5 min.
4. Checar SC-002: disparo dentro de ±2 min do horário agendado.

## Cenário 2 — Ações da notificação (P2 / FR-003/004/010)

1. Repetir cenário 1 e, na notificação, tocar **Adiar 15 min** — **esperado**: som cessa <3 s (SC-003) e re-toque em +15 min.
2. No re-toque, tocar **Tomei** — **esperado**: dose marcada como tomada na tela Hoje; nenhum alarme volta a tocar para essa dose (cadeia cancelada).

## Cenário 3 — Tela de alarme com app em primeiro plano (FR-015)

1. Manter o app aberto na tela Hoje com dose ~3 min à frente.
2. Aguardar o horário — **esperado**: tela em tela cheia com medicamento, hora e ações "Tomei" / "Adiar 15 min" substituindo a notificação; ciclo 60 s / +5 min **sem limite** até o usuário agir.

## Cenário 4 — Configurações de som (P3 / FR-005/006)

1. Abrir `/alarme/config`; tocar prévia de cada som — **esperado**: toca por alguns segundos sem agendar nada.
2. Trocar o som — próximo disparo usa o som novo.
3. Desligar o alarme sonoro — **esperado**: próxima dose apenas notificação silenciosa.

## Cenários de robustez

- **Cadeia background limitada**: dose ignorada no background por >1 h — após ~12 rodadas os re-toques param; dose segue pendente/atrasada na tela Hoje (sem alarmes infinitos). *Nota: limitação da plataforma, documentada em research.md R3.*
- **Reboot (FR-007)**: agendar dose para +30 min → reiniciar o dispositivo → alarme ainda toca no horário.

## Resultado da implementação (2026-10-28)

- `flutter analyze`: **0 issues**. `flutter test`: **suíte verde** (120 testes, incluindo calculator 9, NotificationService 8, router 5, in-app 6, config bloc 4, config page 3, alarme page 2, migração v5 2, repository 3).
- Cenários em device físico Android (reboot, permissões): **pendentes** — exigem dispositivo real com relógio configurável; cobertos aqui pela suíte automatizada no ambiente de teste.
- Decisão T019: toque simples na notificação abre o app na aba **Hoje** (aba raiz); **destaque visual da dose específica ficou para trás** (shortcut) — quando o app abre por alarme, a dose pendente já aparece no grupo do horário em Hoje.
- **Tratamento temporário (FR-008)**: medicamento com dataFim ontem → nenhum alarme; dataFim hoje → alarme toca hoje e para de existir amanhã.
- **Mesmo horário (FR-009)**: 2 medicamentos ativos às 08:00 → 1 alarme com os dois nomes na notificação.
- **Migração v4→v5 (Princípio V)**: app com dados antigos sobe de versão sem perda; `flutter test test/core/database/app_database_migration_test.dart` cobre upgrade + defaults.

## Comandos úteis

```sh
flutter pub get
flutter analyze                  # zero erros/warnings
flutter test                     # suite completo
flutter test test/features/alarme/   # foco da feature
```
