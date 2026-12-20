import 'package:material_ui/material_ui.dart';

import '../../features/alarme/domain/alarme_calculator.dart';
import '../../features/alarme/models/alarme_config.dart';
import '../../features/alarme/repositories/alarme_config_repository.dart';
import '../../features/alarme/repositories/alarme_config_repository_sqflite.dart';
import '../../features/doses/models/registro_dose.dart';
import '../../features/doses/repositories/dose_repository.dart';
import '../../features/doses/repositories/dose_repository_sqflite.dart';
import '../../features/medicamentos/repositories/medicamento_repository.dart';
import '../../features/medicamentos/repositories/medicamento_repository_sqflite.dart';
import 'notification_service.dart';

/// Facade que conecta a agenda local ao [NotificationService]:
/// recalcula os disparos do dia e reagenda as notificações (FR-002).
class AlarmeScheduler {
  AlarmeScheduler({
    NotificationService? service,
    MedicamentoRepository? medicamentoRepository,
    DoseRepository? doseRepository,
    AlarmeConfigRepository? alarmeConfigRepository,
  })  : _service = service ?? NotificationService.instance,
        _medicamentoRepository = medicamentoRepository ?? MedicamentoRepositorySqflite(),
        _doseRepository = doseRepository ?? DoseRepositorySqflite(),
        _alarmeConfigRepository = alarmeConfigRepository ?? AlarmeConfigRepositorySqflite();

  static final AlarmeScheduler instance = AlarmeScheduler();

  final NotificationService _service;
  final MedicamentoRepository _medicamentoRepository;
  final DoseRepository _doseRepository;
  final AlarmeConfigRepository _alarmeConfigRepository;

  /// Recalcula e reagenda os alarmes de [dia]; sem config, emite `null`.
  Future<void> reagendarDia(
    DateTime dia, {
    DateTime? agora,
    AlarmeConfig? configOverride,
  }) async {
    final diaNormalizado = DateTime(dia.year, dia.month, dia.day);
    try {
      final medicamentos = await _medicamentoRepository.getAll();
      final registros = await _doseRepository.getByData(formatarDataIso(diaNormalizado));
      final config = configOverride ?? await _alarmeConfigRepository.carregar();
      final disparos = AlarmeCalculator.disparosDoDia(
        dia: diaNormalizado,
        medicamentos: medicamentos,
        registrosDoDia: registros,
        agora: agora,
      );
      await _service.reagendarDia(
        dia: diaNormalizado,
        disparos: disparos,
        comSom: config.habilitado,
        som: config.som,
        vibracaoHabilitada: config.vibracaoHabilitada,
        alertasCriticos: config.alertasCriticos,
        minutosAdiamento: config.minutosAdiamento,
      );
    } catch (_) {
      // Falha de agenda não pode derrubar o fluxo do usuário: alarmes apenas
      // continuam como estavam até o próximo reagendamento.
    }
  }

  /// Conveniência: reagenda o dia de hoje respeitando o relógio do dispositivo.
  Future<void> reagendarHoje({AlarmeConfig? configOverride}) =>
      reagendarDia(DateTime.now(), configOverride: configOverride);

  /// Recomputa o grupo adiado (a partir do repositório) e rearranja a cadeia
  /// a partir de [novo]: usado pela ação "Adiar 15 min" (contracts §2).
  Future<void> reagendarAdiamento(
    String dataIso,
    TimeOfDay horario,
    DateTime novo, {
    AlarmeConfig? configOverride,
  }) async {
    final dia = DateTime(
      int.parse(dataIso.substring(0, 4)),
      int.parse(dataIso.substring(5, 7)),
      int.parse(dataIso.substring(8, 10)),
    );
    final medicamentos = await _medicamentoRepository.getAll();
    final registros = await _doseRepository.getByData(dataIso);
    final config = configOverride ?? await _alarmeConfigRepository.carregar();
    final grupo = AlarmeCalculator.disparosDoDia(
      dia: dia,
      medicamentos: medicamentos,
      registrosDoDia: registros,
      agora: DateTime.now(),
    ).firstWhere(
      (d) => d.horario == horario,
      orElse: () => DisparoAlarme(
        dataIso: dataIso,
        horario: horario,
        itens: const [],
        noPassado: false,
      ),
    );
    await _service.reagendarPosAdiamento(
      disparo: grupo,
      novoDisparo: novo,
      comSom: config.habilitado,
      som: config.som,
      vibracaoHabilitada: config.vibracaoHabilitada,
      alertasCriticos: config.alertasCriticos,
      minutosAdiamento: config.minutosAdiamento,
    );
  }
}
