import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/alarme/domain/alarme_calculator.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

Medicamento _med({
  required String id,
  required String nome,
  required List<TimeOfDay> horarios,
  DateTime? dataInicio,
  bool usoContinuo = true,
  int? duracaoDias,
}) {
  return Medicamento(
    id: id,
    nome: nome,
    forma: FormaMedicamento.comprimido,
    frequencia: Frequencia.personalizado,
    horarios: horarios,
    dataInicio: dataInicio,
    usoContinuo: usoContinuo,
    duracaoDias: duracaoDias,
    estoqueAtual: 10,
  );
}

void main() {
  final hoje = DateTime(2026, 10, 28);
  final dataIso = formatarDataIso(hoje);

  test('dose ativa hoje gera disparo no horário', () {
    final med = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [med],
      registrosDoDia: const [],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos, hasLength(1));
    expect(disparos.first.horario, const TimeOfDay(hour: 8, minute: 0));
    expect(disparos.first.itens.first.medicamento.id, 'm1');
    expect(disparos.first.deveAlertar, isTrue);
  });

  test('medicamento fora do período de tratamento não gera disparo', () {
    final med = _med(
      id: 'm1',
      nome: 'Xarope',
      horarios: const [TimeOfDay(hour: 8, minute: 0)],
      dataInicio: DateTime(2026, 10, 25),
      usoContinuo: false,
      duracaoDias: 2, // 25 e 26; 28 está fora
    );
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [med],
      registrosDoDia: const [],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos, isEmpty);
  });

  test('dose tomada ou pulada é excluída (não alerta)', () {
    final med = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final tomada = RegistroDose(
      id: RegistroDose.gerarIdAgendado(dataIso, 'm1', const TimeOfDay(hour: 8, minute: 0)),
      medicamentoId: 'm1',
      data: dataIso,
      horario: const TimeOfDay(hour: 8, minute: 0),
      status: StatusDose.tomada,
      registradoEm: 1000,
    );
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [med],
      registrosDoDia: [tomada],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos, hasLength(1));
    expect(disparos.first.deveAlertar, isFalse);
  });

  test('dose silenciada não alerta (mantida no disparo como não-alertável)', () {
    final med = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final silenciada = RegistroDose(
      id: RegistroDose.gerarIdAgendado(dataIso, 'm1', const TimeOfDay(hour: 8, minute: 0)),
      medicamentoId: 'm1',
      data: dataIso,
      horario: const TimeOfDay(hour: 8, minute: 0),
      status: StatusDose.pendente,
      silenciada: true,
      registradoEm: 1000,
    );
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [med],
      registrosDoDia: [silenciada],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos.first.deveAlertar, isFalse);
  });

  test('dois medicamentos no mesmo horário agrupam em um único disparo', () {
    final m1 = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final m2 = _med(id: 'm2', nome: 'Sertralina', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [m1, m2],
      registrosDoDia: const [],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos, hasLength(1));
    expect(disparos.first.itens, hasLength(2));
    expect(disparos.first.mensagemCerta, contains('Dipirona'));
    expect(disparos.first.mensagemCerta, contains('Sertralina'));
  });

  test('horário já passado marca como noPassado (não alerta)', () {
    final amanha = hoje.add(const Duration(days: 1));
    final med = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: amanha,
      medicamentos: [med],
      registrosDoDia: const [],
      agora: DateTime(2026, 10, 29, 10, 0),
    );

    expect(disparos, hasLength(1));
    expect(disparos.first.noPassado, isTrue);
    expect(disparos.first.deveAlertar, isFalse);
  });

  test('dose extra pendente gera disparo no horário dela', () {
    final med = _med(id: 'm1', nome: 'Dipirona', horarios: const [TimeOfDay(hour: 8, minute: 0)]);
    final extra = RegistroDose(
      id: 'extra-1',
      medicamentoId: 'm1',
      data: dataIso,
      horario: const TimeOfDay(hour: 14, minute: 30),
      status: StatusDose.pendente,
      extra: true,
      registradoEm: 1000,
    );
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [med],
      registrosDoDia: [extra],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos, hasLength(2)); // 08:00 agendada + 14:30 extra
    expect(disparos.any((d) => d.horario == const TimeOfDay(hour: 14, minute: 30)), isTrue);
  });

  test('proximosReToques retorna 12 rodadas de +5 minutos', () {
    final disparo = DateTime(2026, 10, 28, 8, 0);
    final retoques = AlarmeCalculator.proximosReToques(disparo: disparo);

    expect(retoques, hasLength(12));
    expect(retoques.first, DateTime(2026, 10, 28, 8, 5));
    expect(retoques.last, DateTime(2026, 10, 28, 9, 0));
  });

  test('a mensagem do disparo lista medicamentos com dose e horário em pt-BR', () {
    final m1 = Medicamento(
      id: 'm1',
      nome: 'Dipirona',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.personalizado,
      horarios: const [TimeOfDay(hour: 8, minute: 0)],
      doseValor: 2,
      doseUnidade: 'comprimidos',
    );
    final disparos = AlarmeCalculator.disparosDoDia(
      dia: hoje,
      medicamentos: [m1],
      registrosDoDia: const [],
      agora: DateTime(2026, 10, 28, 5, 0),
    );

    expect(disparos.first.mensagemCerta, contains('08:00'));
    expect(disparos.first.mensagemCerta, contains('2 comprimidos'));
  });
}
