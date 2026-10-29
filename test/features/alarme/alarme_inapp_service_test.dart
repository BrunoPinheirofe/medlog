import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/services/alarme_inapp_service.dart';
import 'package:medlog/core/services/alarme_scheduler.dart';
import 'package:medlog/core/services/notification_service.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../core/services/notificacao_acoes_router_test.dart'
    show FakeConfigRepo, FakeDoseRepo, FakeMedRepo;
import '../../core/services/notification_service_test.dart' show FakeCanal;

void main() {
  final hoje = DateTime(2027, 2, 3);
  final agora = DateTime(2027, 2, 3, 8, 1);

  Medicamento med(String id, String nome) => Medicamento(
        id: id,
        nome: nome,
        forma: FormaMedicamento.comprimido,
        frequencia: Frequencia.personalizado,
        horarios: const [TimeOfDay(hour: 8, minute: 0)],
        doseValor: 1,
        doseUnidade: 'comprimido',
      );

  test('dispara vigia quando o horário de uma dose pendente vence', () async {
    final medRepo = FakeMedRepo([med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
      toleranciaAtraso: const Duration(minutes: 2),
    );

    await service.verificarAgora(agora: DateTime(2027, 2, 3, 7, 59));
    expect(service.disparoAtivo, isNull); // horário ainda não venceu

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo?.horario, const TimeOfDay(hour: 8, minute: 0));
    expect(service.disparoAtivo?.mensagemCerta, contains('Dipirona'));
    expect(service.configAtual.habilitado, isTrue);
  });

  test('não re-dispara o mesmo grupo no mesmo dia (janela de 2 min)', () async {
    final service = AlarmeInappService(
      medicamentoRepository: FakeMedRepo([med('m1', 'Dipirona')]),
      doseRepository: FakeDoseRepo(),
      alarmeConfigRepository: FakeConfigRepo(),
    );

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo, isNotNull);

    service.encerrarDisparo();
    await service.verificarAgora(agora: DateTime(2027, 2, 3, 8, 2));
    expect(service.disparoAtivo, isNull); // já disparou uma vez hoje
  });

  test('dose tomada não reativa disparo na janela', () async {
    final medAgendado = med('m1', 'Dipirona');
    final dataIso = formatarDataIso(hoje); // usado dentro do registro abaixo
    final doseRepo = FakeDoseRepo([
      RegistroDose(
        id: RegistroDose.gerarIdAgendado(dataIso, 'm1', const TimeOfDay(hour: 8, minute: 0)),
        medicamentoId: 'm1',
        data: dataIso,
        horario: const TimeOfDay(hour: 8, minute: 0),
        status: StatusDose.tomada,
        registradoEm: 1000,
      ),
    ]);
    final service = AlarmeInappService(
      medicamentoRepository: FakeMedRepo([medAgendado]),
      doseRepository: doseRepo,
      alarmeConfigRepository: FakeConfigRepo(),
    );

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo, isNull);
  });

  test('"Tomei" na tela registra o grupo e encerra o disparo', () async {
    final listaInicial = [med('m1', 'Dipirona'), med('m2', 'Sertralina')];
    final medRepo = FakeMedRepo(listaInicial);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: AlarmeScheduler(
        service: NotificationService(canal: FakeCanal()),
        medicamentoRepository: medRepo,
        doseRepository: doseRepo,
        alarmeConfigRepository: configRepo,
      ),
    );

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo, isNotNull);

    await service.tomada();

    expect(service.disparoAtivo, isNull);
    expect(
      doseRepo.registros.values.every((r) => r.status == StatusDose.tomada),
      isTrue,
    );
    expect(doseRepo.registros, hasLength(2));
  });

  test('"Adiar 15 min" reagenda e encerra o disparo atual', () async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: AlarmeScheduler(
        service: NotificationService(canal: canal),
        medicamentoRepository: medRepo,
        doseRepository: doseRepo,
        alarmeConfigRepository: configRepo,
      ),
    );

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo, isNotNull);

    await service.adiado(agora: agora);

    expect(service.disparoAtivo, isNull);
    expect(canolAgendadoPrimeiraRodada(canal), DateTime(2027, 2, 3, 8, 16));
  });

  test('config desligada (habilitado=false) é repassada ao serviço', () async {
    final configRepo = FakeConfigRepo();
    await configRepo.salvar(const AlarmeConfig(som: 'sino', habilitado: false));
    final service = AlarmeInappService(
      medicamentoRepository: FakeMedRepo([med('m1', 'Dipirona')]),
      doseRepository: FakeDoseRepo(),
      alarmeConfigRepository: configRepo,
    );

    await service.verificarAgora(agora: agora);
    expect(service.disparoAtivo, isNotNull);
    expect(service.configAtual.habilitado, isFalse);
    expect(service.configAtual.som, 'sino');
  });
}

/// Primeira rodada agendada pela cadeia OS (adiado +15 → 08:16 e rodada 0 = próprio 08:15).
DateTime? canolAgendadoPrimeiraRodada(FakeCanal canal) {
  final base = AlarmeAgendamentoPlaceholder(
    dataIso: '2027-02-03',
    horario: const TimeOfDay(hour: 8, minute: 0),
  ).baseId;
  final rodada = canal.agendados.where((a) => a.id == base * 100).toList();
  return rodada.isEmpty ? null : rodada.first.disparo;
}
