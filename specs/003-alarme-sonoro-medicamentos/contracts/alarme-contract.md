# Contratos: Alarme sonoro de medicamentos

Data: 2026-10-28 | Feature: 003-alarme-sonoro-medicamentos

Contratos internos (app não expõe APIs externas — tudo offline local). Assinaturas em Dart, alvo de implementação e testes.

## 1. AlarmeCalculator (motor puro — domain)

```dart
class DisparoAlarme {
  final String dataIso;            // YYYY-MM-DD
  final TimeOfDay horario;         // HH:mm
  final List<Medicamento> medicamentos; // grupo do mesmo horário (FR-009)
  final bool noPassado;            // já passou hoje (não gera alarme)
}

class AlarmeCalculator {
  /// Todos os disparos do dia [dia], ordenados por horário:
  /// doses agendadas dos medicamentos ativos em [dia] (estaAtivoNaData +
  /// horários) + doses extras com registro pendente; doses já tomadas/puladas
  /// são EXCLUÍDAS (FR-008/FR-010). Agrupadas por horário (FR-009).
  static List<DisparoAlarme> disparosDoDia({
    required DateTime dia,
    required List<Medicamento> medicamentos,
    required List<RegistroDose> registrosDoDia,
  });

  /// Cadeia de re-toques background: horários at +5 min × [maxRodadas].
  static List<DateTime> proximosRetoquesDisparo({
    required DateTime disparo,
    int maxRodadas = 12,   // default; in-app não usa (sem limite)
  });
}
```

Regras: horário no passado → não agendar (edge case); mesmo horário → 1 disparo único.

## 2. NotificationService (core/services)

```dart
class NotificationService {
  Future<void> init();                         // plugin + canais + handlers (idempotente)
  Future<bool> garantirPermissoes();           // POST_NOTIFICATIONS + exact (Android); iOS notification auth
  Future<void> reagendarDia({                  // RE-AGENDAMENTO COMPLETO (FR-002):
    required String dataIso,                   //   cancela cadeias do dia e agenda de novo
    required List<DisparoAlarme> disparos,     //   a partir do AlarmeCalculator
    required bool comSom,                      //   config habilitado
    required String som,                       //   config som
  });
  Future<void> cancelarCadeia({required String dataIso, required String horario}); // FR-004/010
  Future<void> reagendarPosAdiamento({required String dataIso, required String horario,
      required DateTime novoDisparo});         // FR-003 (adiar 15 min)
}
```

- Ações da notificação: `"tomei"`, `"adiar"` — resolvidas via `onDidReceiveNotificationResponse` com `payload` JSON `{data, horario, medicamentoIds}` e roteadas para `DosesBloc`.
- Android channel: id `alarme_doses`, som = `AudioAttributesUsage.alarm`, `timeoutAfter: 60s` por disparo.
- Assinatura estável para implementação e testes — nada mais é público.

## 3. AlarmeConfigRepository (feature/alarme/repositories)

```dart
abstract class AlarmeConfigRepository {
  Future<AlarmeConfig> carregar();             // defaults se inexistente (após migração)
  Future<void> salvar(AlarmeConfig config);    // ligar/desligar som, escolher som (FR-005/006)
}
```

## 4. AlarmeConfigBloc (feature/alarme/bloc)

```dart
sealed class AlarmeConfigEvent extends Equatable {}
class CarregarConfig extends AlarmeConfigEvent {}
class AlternarSom extends AlarmeConfigEvent {}            // ligar/desligar (FR-005)
class AlterarSom extends AlarmeConfigEvent { final String somId; }   // FR-006

sealed class AlarmeConfigState extends Equatable {}
class AlarmeConfigCarregando extends AlarmeConfigState {}
class AlarmeConfigPronta extends AlarmeConfigState {      // som, habilitado
  final String som; final bool habilitado;
}
```

## 5. Rotas de UI

- `/alarme` — tela em tela cheia (FR-015). Parâmetros: `DisparoAlarme`. Ações: **Tomei** (registra dose e para o som), **Adiar 15 min** (reagenda o in-app com o mesmo ciclo). Sem botão "fechar/dispensar" — a dose nunca é tratada como "esquecida" (a notificação apenas informa).
- `/alarme/config` (acessível por Configurações / seções de alarme) — seletor de som (3 opções), botão de prévia (não agenda nada), interruptor de sons (FR-005/006).

## 6. Manifest (Android) — contrato de plataforma

- Permissões: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` (R2), `SCHEDULE_EXACT_ALARM` (R8), `VIBRATE`.
- Receivers do plugin: `ScheduledNotificationReceiver` + `ScheduledNotificationBootReceiver` (reagendamento pós-boot, FR-007).
- Canal de notificação com som de alarme + `timeoutAfter` 60 s.
