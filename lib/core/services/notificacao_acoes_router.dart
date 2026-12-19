import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/alarme/models/alarme_config.dart';
import '../../features/alarme/repositories/alarme_config_repository.dart';
import '../../features/alarme/repositories/alarme_config_repository_sqflite.dart';
import '../../features/medicamentos/repositories/medicamento_repository.dart';
import '../../features/medicamentos/repositories/medicamento_repository_sqflite.dart';
import '../../features/doses/models/registro_dose.dart';
import '../../features/doses/repositories/dose_repository.dart';
import '../../features/doses/repositories/dose_repository_sqflite.dart';
import 'alarme_inapp_service.dart';
import 'alarme_scheduler.dart';
import 'notification_service.dart';
import '../../features/medicamentos/domain/schedule_calculator.dart';

/// Roteia as interações com a notificação do alarme (contracts §2/§6):
/// interrompe o som na hora (FR-004), registra "Tomei"/"Pular" e re-agenda
/// "Adiar 15 min" (repetível, FR-003).
class NotificacaoAcoesRouter {
  NotificacaoAcoesRouter({
    DoseRepository? doseRepository,
    MedicamentoRepository? medicamentoRepository,
    AlarmeScheduler? scheduler,
    NotificationService? service,
    AlarmeInappService? inappService,
    AlarmeConfigRepository? alarmeConfigRepository,
  })  : _doseRepository = doseRepository ?? DoseRepositorySqflite(),
        _medicamentoRepository = medicamentoRepository ?? MedicamentoRepositorySqflite(),
        _scheduler = scheduler ?? AlarmeScheduler.instance,
        _service = service ?? NotificationService.instance,
        _inappService = inappService ?? AlarmeInappService.instance,
        _alarmeConfigRepository = alarmeConfigRepository ?? AlarmeConfigRepositorySqflite();

  final DoseRepository _doseRepository;
  final MedicamentoRepository _medicamentoRepository;
  final AlarmeScheduler _scheduler;
  final NotificationService _service;
  final AlarmeInappService _inappService;
  final AlarmeConfigRepository _alarmeConfigRepository;

  /// Recebe a resposta completa vinda do plugin (clique/ação).
  Future<void> executarResposta(NotificationResponse response) async {
    final decod = decodificarRespostaNotificacao(
      payload: response.payload,
      actionId: response.actionId,
    );
    // Para o som imediatamente, qualquer interação (FR-004).
    if (response.id != null) {
      await _service.cancelarNotificacao(response.id!);
    }
    final acao = decod.acao;
    if (acao == null || decod.payload == null) return; // toque simples → app abre na tela Hoje
    return executarAcao(acao, decod.payload!);
  }

  Future<void> executarAcao(
    AcoesAlarme acao,
    AlarmePayload payload, {
    int? notificacaoId,
    DateTime? agora,
  }) async {
    switch (acao) {
      case AcoesAlarme.tomei:
        await _registrarGrupo(payload, StatusDose.tomada, agora: agora);

      case AcoesAlarme.pular:
        await _registrarGrupo(payload, StatusDose.pulada, agora: agora);

      case AcoesAlarme.adiar:
        // Cancela a cadeia atual e reagenda a dose usando a duração configurada.
        final horario = ScheduleCalculator.parse(payload.horario);
        var config = const AlarmeConfig();
        try {
          config = await _alarmeConfigRepository.carregar();
        } catch (_) {}
        final novo = (agora ?? DateTime.now()).add(
          Duration(minutes: config.minutosAdiamento),
        );
        await _scheduler.reagendarAdiamento(
          payload.dataIso,
          horario,
          novo,
          configOverride: config,
        );
    }
    _inappService.notificarMudancaExterna();
  }

  Future<void> _registrarGrupo(
    AlarmePayload payload,
    StatusDose status, {
    DateTime? agora,
  }) async {
    final horario = ScheduleCalculator.parse(payload.horario);
    for (final medId in payload.medicamentoIds) {
      final med = await _medicamentoRepository.getById(medId);
      if (med == null) continue;
      await _doseRepository.registrarStatusDose(
        medicamento: med,
        dataIso: payload.dataIso,
        horario: horario,
        novoStatus: status,
      );
    }
    // Recalcula a agenda do dia: doses concluídas deixam de alertar (FR-010)
    // e doses pendentes do mesmo horário continuam com cadeia viva.
    await _scheduler.reagendarDia(_diaDo(payload.dataIso), agora: agora);
  }

  DateTime _diaDo(String dataIso) => DateTime(
        int.parse(dataIso.substring(0, 4)),
        int.parse(dataIso.substring(5, 7)),
        int.parse(dataIso.substring(8, 10)),
      );
}
