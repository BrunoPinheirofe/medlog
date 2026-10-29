# Research: Alarme sonoro de medicamentos

Feature: 003-alarme-sonoro-medicamentos | Data: 2026-10-28

## R1 — Agendamento de alarmes audíveis no horário da dose

**Decision**: `flutter_local_notifications` ^22.3.1 (já no pubspec) com `zonedSchedule` e `AndroidScheduleMode.exactAllowWhileIdle`; canal Android dedicado com `AudioAttributesUsage.alarm` (som persistente do canal). No iOS, som de notificação padrão (critical alerts exigem entitlement e estão fora de escopo).

**Rationale**: dependência já instalada; funciona offline, suporta ações na notificação, `timeoutAfter` (interrompe o som após ~60 s), `fullScreenIntent` no Android e reagendamento automático no boot.

**Alternatives considered**: package `alarm` (áudio via plugin; menos integração com ações/notificações e nova dependência); AlarmManager nativo puro (custo alto sem ganho).

## R2 — Reagendamento pós-reboot (FR-007 / SC-005)

**Decision**: registrar no `AndroidManifest.xml` os receivers oficiais do plugin (`ScheduledNotificationReceiver` e `ScheduledNotificationBootReceiver` com filtro `BOOT_COMPLETED`/`MY_PACKAGE_REPLACED`/`QUICKBOOT_POWERON`) e a permissão `RECEIVE_BOOT_COMPLETED`; o plugin re-agenda as notificações pendentes sozinho no boot.

**Rationale**: documentação oficial do plugin indica que o reschedule no boot é embutido, bastando o setup no manifest — sem `workmanager` nem receiver nativo próprio.

**Alternatives considered**: `flutter_background_fetch` (desnecessário hoje, dependência extra); receiver nativo próprio com Flutter engine headless (complexidade alta sem ganho).

## R3 — Ciclo "toca ~60 s, re-toca a cada ~5 min" (FR-014)

**Decision**: dois mecanismos, por rota:
- **In-app (app em primeiro plano)**: Timer Dart controla o ciclo real — toca por ~60 s, silencia e programa o re-toque +5 min **sem limite**, até o usuário agir (regra da clarificação). Cumple também FR-015.
- **Sistema operacional (app fechado/segundo plano)**: ao agendar o alarme da dose, pré-agendar uma **cadeia** de re-toques a cada +5 min (cada um com `timeoutAfter: 60 s`). "Tomei"/"Pular" cancela toda a cadeia; "Adiar 15 min" cancela a cadeia restante e reagenda a dose em +15 min com cadeia nova. A cadeia em background é **limitada a 12 rodadas** (~1 h após o disparo inicial) por causa do limite de ~500 alarmes do AlarmManager (Samsung) e do custo de pré-agendar cadeias infinitas; após a última rodada, a dose permanece visível como pendente/atrasada na tela Hoje.

**Rationale**: o plugin não acorda o Dart quando uma notificação agendada simplesmente aparece (sem interação), então reagendar no momento do disparo não funciona com app fechado; pré-agendar a cadeia é a única forma offline. No caminho in-app o ciclo sem limite vale normalmente.

**Alternatives considered**: foreground service com AudioPlayer gerenciando som infinito (complexo: service + otimização de bateria); som do canal Android em loop sem fim (irritante e contradiz o ciclo decidido na spec).

**Deve ser apontado ao usuário**: FR-014 ("até o usuário agir") vale integralmente no caminho in-app; no background a cadeia termina após 12 rodadas por limitação da plataforma.

## R4 — Agrupamento por horário (FR-009) e payload

**Decision**: 1 disparo por (data, horário); `alarme_calculator` agrupa por horário todos os medicamentos ativos (mesma lógica de `GrupoHorarioDoses` da tela Hoje). Payload da notificação: JSON `{ "data": "YYYY-MM-DD", "horario": "HH:mm", "medicamentoIds": [...] }` para que o app recarregue os detalhes.

**Rationale**: reusa a agrupação já existente na tela Hoje, evita total de sons em sequência e mantém notificação única por horário, como pede a spec.

**Alternatives considered**: 1 alarme por medicamento (mais fácil de agendar, porém toca em sequência — rejeitado).

## R5 — Armazenamento das configurações de alarme

**Decision**: tabela `alarme_config` no SQLite existente com migração v4→v5 idempotente; linha única `(id=1, som, habilitado)`, acessível via `AlarmeConfigRepository` (interface) + implementação `AlarmeConfigRepositorySqflite`.

**Rationale**: mantém a única pilha de persistência local (Princípios I/III) e o pipeline de migração já testado (Princípio V), sem nova dependência para um dado mínimo.

**Alternatives considered**: `shared_preferences` (padrão para settings no Flutter, mas adicionaria dependência e uma segunda pilha de persistência ao app).

## R6 — Sons gentis (FR-006) e reprodução in-app

**Decision**: 3 tons curtos gerados por script Python (`wave`, sem dependências) com envelope suave (~2 s), empacotados em `assets/sounds/`. Prévia e som do caminho in-app via `audioplayers`.

**Rationale**: zero licenciamento externo; arquivos pequenos e determinísticos (reproduzíveis no repo). `audioplayers` é padrão de facto para reproduzir assets em Flutter.

**Alternatives considered**: tons nativos do sistema como fallback (mantidos quando o usuário não troca o som); sons de terceiros (licença/peso).

## R7 — Tela de alarme em primeiro plano (FR-015)

**Decision**: disparo in-app por `Timer` baseado no `alarme_calculator`; rota dedicada utilizada como full-screen dialog com som in-app e ações "Tomei"/"Adiar 15 min". O caminho do SO continua cuidando de app fechado/segundo plano.

**Rationale**: detectar "app em primeiro plano" a partir da notificação do SO não é confiável entre plataformas; o caminho in-app é determinístico, testável e cumpre SC-002/SC-003 com precisão.

**Alternatives considered**: `fullScreenIntent` Android (confiável apenas com tela bloqueada e sujeito a OEMs).

## R8 — Permissões (FR-011)

**Decision Android**: `POST_NOTIFICATIONS` (runtime, API 33+); `SCHEDULE_EXACT_ALARM` declarada + `requestExactAlarmsPermission()` no primeiro agendamento, com fallback `inexactAllowWhileIdle` quando negada (com aviso educado de possível atraso). `USE_EXACT_ALARM` (restringido pelo Play) foi rejeitado.

**Decision iOS**: permissão de notificação padrão no primeiro agendamento; critical alerts ficam fora de escopo.

**Rationale**: degradação educada já prevista na spec (edge case "Permissões recusadas"); nenhum bloqueio de uso.
