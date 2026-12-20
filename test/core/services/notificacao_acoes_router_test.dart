import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/services/alarme_inapp_service.dart';
import 'package:medlog/core/services/alarme_scheduler.dart';
import 'package:medlog/core/services/notificacao_acoes_router.dart';
import 'package:medlog/core/services/notification_service.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/doses/repositories/dose_repository.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';
import 'package:medlog/features/medicamentos/repositories/medicamento_repository.dart';

import 'notification_service_test.dart' show FakeCanal;

class FakeMedRepo implements MedicamentoRepository {
  final Map<String, Medicamento> _meds;

  FakeMedRepo(List<Medicamento> initial) : _meds = {for (final m in initial) m.id: m};

  @override
  Future<Medicamento?> getById(String id) async => _meds[id];

  @override
  Future<List<Medicamento>> getAll() async => _meds.values.toList();

  @override
  Future<void> save(Medicamento medicamento) async => _meds[medicamento.id] = medicamento;

  @override
  Future<void> delete(String id) async => _meds.remove(id);

  @override
  Future<void> updateEstoque(String id, double estoqueAtual, int estoqueMinimo) async {}
}

class FakeDoseRepo implements DoseRepository {
  final registros = <String, RegistroDose>{};

  FakeDoseRepo([List<RegistroDose> initial = const []]) {
    for (final r in initial) {
      registros[r.id] = r;
    }
  }

  @override
  Future<List<RegistroDose>> getByData(String dataIso) async =>
      registros.values.where((r) => r.data == dataIso).toList();

  @override
  Future<List<RegistroDose>> getPeriodo(String dataInicioIso, String dataFimIso) async =>
      registros.values
          .where((r) => r.data.compareTo(dataInicioIso) >= 0 && r.data.compareTo(dataFimIso) <= 0)
          .toList();

  @override
  Future<void> registrarStatusDose({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
    required StatusDose novoStatus,
  }) async {
    final id = RegistroDose.gerarIdAgendado(dataIso, medicamento.id, horario);
    final anterior = registros[id];
    registros[id] = RegistroDose(
      id: id,
      medicamentoId: medicamento.id,
      data: dataIso,
      horario: horario,
      status: novoStatus,
      silenciada: anterior?.silenciada ?? false,
      registradoEm: DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> registrarSilenciarDose({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
    required bool silenciada,
  }) async {}

  @override
  Future<void> registrarDoseExtra({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
  }) async {}

  @override
  Future<void> removerDoseExtra({
    required String registroId,
    required String medicamentoId,
  }) async {}
}

class FakeConfigRepo implements AlarmeConfigRepository {
  AlarmeConfig _config = const AlarmeConfig();

  @override
  Future<AlarmeConfig> carregar() async => _config;

  @override
  Future<void> salvar(AlarmeConfig config) async => _config = config;
}

Medicamento _med(String id, String nome) => Medicamento(
      id: id,
      nome: nome,
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.personalizado,
      horarios: const [TimeOfDay(hour: 8, minute: 0)],
      doseValor: 1,
      doseUnidade: 'comprimido',
    );

void main() {
  final dia = DateTime(2027, 2, 3);
  final agora = DateTime(2027, 2, 3, 8, 0);
  final dataIso = formatarDataIso(dia);

  NotificationResponse resposta({
    String? actionId,
    required String payload,
    int? id,
  }) =>
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotificationAction,
        actionId: actionId,
        payload: payload,
        id: id,
      );

  AlarmePayload payload(List<String> medIds) => AlarmePayload(
        dataIso: dataIso,
        horario: '08:00',
        medicamentoIds: medIds,
      );

  test('"Tomei" registra todas as doses do grupo e cancela a cadeia (FR-003/004)', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona'), _med('m2', 'Sertralina')]);
    final doseRepo = FakeDoseRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
    );

    await router.executarAcao(AcoesAlarme.tomei, payload(['m1', 'm2']), agora: agora);

    for (final med in ['m1', 'm2']) {
      final registro = doseRepo.registros[RegistroDose.gerarIdAgendado(
        dataIso,
        med,
        const TimeOfDay(hour: 8, minute: 0),
      )];
      expect(registro?.status, StatusDose.tomada);
    }
    // Resposta do reagendarDia: grupo todo tomado → não agenda (só cancela).
    expect(canal.agendados, isEmpty);
    expect(canal.cancelados, hasLength(13));
  });

  test('"Adiar 15 min" reagenda a dose com primeira rodada +15 min (FR-003)', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
    );

    await router.executarAcao(AcoesAlarme.adiar, payload(['m1']), agora: agora);

    // Cancela a cadeia antiga e agenda nova a partir de +15 min.
    expect(canal.cancelados, isNotEmpty);
    final novos = canal.agendados;
    expect(novos, isNotEmpty);
    expect(novos.first.disparo, agora.add(const Duration(minutes: 15)));
    expect(novos.first.corpo, contains('Dipirona'));
    expect(novos, hasLength(13));
  });

  test('toque simples na notificação (sem action) não registra nem adia', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
    );

    await router.executarResposta(resposta(payload: payload(['m1']).toJson(), id: 7777));

    expect(doseRepo.registros, isEmpty);
    expect(canal.agendados, isEmpty);
    expect(canal.cancelados, contains(7777)); // som para na interação (FR-004)
  });

  test('executarResposta com action "tomei" via objeto completo do plugin', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
    );

    await router.executarResposta(
      resposta(actionId: 'tomei', payload: payload(['m1']).toJson(), id: 44000),
    );

    final registro = doseRepo.registros.values.single;
    expect(registro.status, StatusDose.tomada);
    expect(registro.medicamentoId, 'm1');
    expect(canal.cancelados, contains(44000));
  });

  test('adiar 2 seguidas ainda oferece a cadeia (sem limite, FR-003)', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
    );

    var atual = agora;
    // Primeiro adiar: +15 min do disparo original (08:00 → 08:15+15).
    await router.executarAcao(AcoesAlarme.adiar, payload(['m1']), agora: atual);
    final rodada1 = canal.agendados.firstWhere(
      (a) => a.id == AlarmeAgendamentoPlaceholder(
        dataIso: dataIso,
        horario: const TimeOfDay(hour: 8, minute: 0),
      ).baseId * 100,
    );
    final primeiroAdiado = rodada1.disparo;
    expect(primeiroAdiado, atual.add(const Duration(minutes: 15)));

    // Segundo adiar a partir do novo horário: ainda reagenda (repetível).
    final agendadosAntes = canal.agendados.length;
    atual = primeiroAdiado;
    await router.executarAcao(AcoesAlarme.adiar, payload(['m1']), agora: atual);

    // Segunda cadeia: primeira rodada +15 min a partir de [primeiroAdiado].
    final segundoAdiado = canal.agendados[agendadosAntes].disparo;
    expect(segundoAdiado, atual.add(const Duration(minutes: 15)));
    final rodada12 = canal.agendados.last.disparo;
    expect(rodada12, segundoAdiado.add(const Duration(minutes: 60)));
    expect(doseRepo.registros, isEmpty); // nada foi tomado
  });

  test('"Pular" via resposta da notificação registra pulada, cancela cadeia e notifica UI',
      () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
    );
    final inappService = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: scheduler,
    );
    final revisaoAntes = inappService.revisaoAgenda;
    final router = NotificacaoAcoesRouter(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      scheduler: scheduler,
      service: NotificationService(canal: canal),
      inappService: inappService,
    );

    await router.executarResposta(
      resposta(actionId: 'pular', payload: payload(['m1']).toJson(), id: 55000),
    );

    final registro = doseRepo.registros.values.single;
    expect(registro.status, StatusDose.pulada);
    expect(registro.medicamentoId, 'm1');
    expect(canal.cancelados, contains(55000));
    expect(canal.agendados, isEmpty);
    expect(canal.cancelados, hasLength(14)); // 1 id da resposta + 13 da cadeia
    expect(inappService.revisaoAgenda, revisaoAntes + 1);
  });
}
