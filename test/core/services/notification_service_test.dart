import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/services/notification_service.dart';
import 'package:medlog/features/alarme/domain/alarme_calculator.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

/// Grava tudo que o serviço pede ao canal — permite verificar IDs, payloads
/// e títulos sem plugin real.
class FakeCanal implements AlarmeCanal {
  final agendados = <AlarmeAgendamento>[];
  final cancelados = <int>[];

  @override
  Future<void> inicializar() async {}

  @override
  Future<void> agendar(AlarmeAgendamento agendamento) async {
    agendados.add(agendamento);
  }

  @override
  Future<void> cancelar(int id) async {
    cancelados.add(id);
  }

  @override
  Future<bool> garantirPermissoes() async => true;
}

Medicamento _med(String id, String nome, TimeOfDay horario) => Medicamento(
      id: id,
      nome: nome,
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.personalizado,
      horarios: [horario],
      doseValor: 1,
      doseUnidade: 'comprimido',
    );

void main() {
  final dia = DateTime(2027, 2, 3);
  final agora = DateTime(2026, 10, 28, 20, 50);

  DisparoAlarme testeDisparo(
    List<Medicamento> meds,
    List<RegistroDose> registros, {
    DateTime? agoraOverride,
  }) =>
      AlarmeCalculator.disparosDoDia(
        dia: dia,
        medicamentos: meds,
        registrosDoDia: registros,
        agora: agoraOverride ?? agora,
      ).first;

  test('reagendarDia cancela cadeias antigas e agenda disparo + 12 rodadas', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);
    final disparo = testeDisparo([_med('m1', 'Dipirona', const TimeOfDay(hour: 8, minute: 0))], const []);

    await service.reagendarDia(dia: dia, disparos: [disparo], comSom: true, som: 'sino');

    // 1 disparo inicial + 12 re-toques
    expect(canal.agendados, hasLength(13));
    expect(canal.agendados.every((a) => a.corpo.contains('Dipirona')), isTrue);
    expect(canal.agendados.every((a) => a.comSom && a.som == 'sino'), isTrue);
    expect(canal.agendados.first.disparo, DateTime(2027, 2, 3, 8, 0));
    expect(canal.agendados[1].disparo, DateTime(2027, 2, 3, 8, 5));
    expect(canal.agendados.last.disparo, DateTime(2027, 2, 3, 9, 0));

    // payload decodificável e with o medicamento do grupo
    final payload = AlarmePayload.fromJson(canal.agendados.first.payload);
    expect(payload.dataIso, '2027-02-03');
    expect(payload.horario, '08:00');
    expect(payload.medicamentoIds, ['m1']);

    // id derivada da base; títulos gentis
    expect(canal.agendados.first.titulo, 'Hora do seu medicamento');
  });

  test('reagendarDia não agenda nada no passado e cancela a cadeia do grupo', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);
    final disparo = testeDisparo([_med('m1', 'Dipirona', const TimeOfDay(hour: 8, minute: 0))], const []);

    await service.reagendarDia(
      dia: dia,
      disparos: [disparo],
      comSom: true,
      som: 'padrao',
    );
    // agora = 05:00 e fecha à 08:00 — disparo é futuro; agora teste com grupo passado:
    final disparoPassado = testeDisparo(
      [_med('m2', 'Sertralina', const TimeOfDay(hour: 3, minute: 0))],
      const [],
      agoraOverride: DateTime(2027, 2, 3, 10, 0),
    );
    expect(disparoPassado.deveAlertar, isFalse);

    final canal2 = FakeCanal();
    await NotificationService(canal: canal2).reagendarDia(
      dia: dia,
      disparos: [disparoPassado],
      comSom: true,
      som: 'padrao',
    );
    expect(canal2.agendados.where((a) => a.id == (disparoPassado.baseId * 100)), isEmpty);
    expect(canal2.cancelados, hasLength(13)); // cadeia inteira cancelada
  });

  test('dose tomada (deveAlertar false) não gera agendamento, só cancelamento', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);
    final dataIso = formatarDataIso(dia);
    final tomada = RegistroDose(
      id: RegistroDose.gerarIdAgendado(dataIso, 'm1', const TimeOfDay(hour: 8, minute: 0)),
      medicamentoId: 'm1',
      data: dataIso,
      horario: const TimeOfDay(hour: 8, minute: 0),
      status: StatusDose.tomada,
      registradoEm: 1000,
    );
    final disparo = testeDisparo([_med('m1', 'Dipirona', const TimeOfDay(hour: 8, minute: 0))], [tomada]);

    await service.reagendarDia(dia: dia, disparos: [disparo], comSom: true, som: 'padrao');

    expect(canal.agendados, isEmpty);
    expect(canal.cancelados, hasLength(13));
  });

  test('cancelarCadeia cancela todas as rodadas do grupo (FR-010)', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);

    await service.cancelarCadeia(
      dataIso: '2027-02-03',
      horario: const TimeOfDay(hour: 12, minute: 30),
    );

    final base = AlarmeAgendamentoPlaceholder(
      dataIso: '2027-02-03',
      horario: const TimeOfDay(hour: 12, minute: 30),
    ).baseId;
    expect(canal.cancelados, hasLength(13));
    expect(canal.cancelados, contains(idDaRodada(base, 0)));
    expect(canal.cancelados, contains(idDaRodada(base, 12)));
  });

  test('reagendarPosAdiamento agenda a cadeia em +15 min (FR-003)', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);
    final disparo = testeDisparo([_med('m1', 'Dipirona', const TimeOfDay(hour: 12, minute: 0))], const []);

    await service.reagendarPosAdiamento(
      disparo: disparo,
      novoDisparo: DateTime(2027, 2, 3, 12, 15),
      comSom: true,
      som: 'padrao',
    );

    expect(canal.agendados, hasLength(13));
    expect(canal.agendados.first.disparo, DateTime(2027, 2, 3, 12, 15));
    expect(canal.agendados[1].disparo, DateTime(2027, 2, 3, 12, 20));
    // a cadeia antiga do horário 12:00 foi cancelada
    expect(canal.cancelados, isNotEmpty);
  });

  test('comSom=false agenda notificação sem som (FR-005)', () async {
    final canal = FakeCanal();
    final service = NotificationService(canal: canal);
    final disparo = testeDisparo([_med('m1', 'Dipirona', const TimeOfDay(hour: 8, minute: 0))], const []);

    await service.reagendarDia(dia: dia, disparos: [disparo], comSom: false, som: 'padrao');

    expect(canal.agendados.every((a) => !a.comSom), isTrue);
  });

  test('ids da cadeia são determinísticas e colidem apenas dentro do grupo', () {
    final a = AlarmeAgendamentoPlaceholder(
      dataIso: '2027-02-03',
      horario: const TimeOfDay(hour: 8, minute: 0),
    ).baseId;
    final b = AlarmeAgendamentoPlaceholder(
      dataIso: '2027-02-03',
      horario: const TimeOfDay(hour: 9, minute: 0),
    ).baseId;

    expect(a, isNot(equals(b)));
    final ids = {for (var i = 0; i <= 12; i++) idDaRodada(a, i)};
    expect(ids, hasLength(13));
    expect(ids.intersection({for (var i = 0; i <= 12; i++) idDaRodada(b, i)}), isEmpty);
  });
}
