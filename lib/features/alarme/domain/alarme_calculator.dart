import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../../doses/models/registro_dose.dart';
import '../../medicamentos/models/medicamento.dart';

/// Grupo de doses que dispara no mesmo instante (dia + horário).
class DisparoAlarme extends Equatable {
  final String dataIso;
  final TimeOfDay horario;
  final List<ItemDoseDia> itens;

  /// `true` quando o horário já passou no dia (não se agenda alarme no passado).
  final bool noPassado;

  const DisparoAlarme({
    required this.dataIso,
    required this.horario,
    required this.itens,
    required this.noPassado,
  });

  /// `true` quando ainda vale tocar alarme: alguma dose pendente, não silenciada
  /// e com horário futuro (FR-008/FR-010).
  bool get deveAlertar =>
      !noPassado && itens.any((item) => !item.isTomada && !item.isPulada && !item.silenciada);

  /// Texto acolhedor (FR-012) do alarme: medicamentos com dose e a hora (pt-BR).
  String get mensagemCerta {
    final h = horario.hour.toString().padLeft(2, '0');
    final m = horario.minute.toString().padLeft(2, '0');

    final itensTexto = <String>[];
    for (final item in itens) {
      final dose = item.medicamento.descricaoDose;
      itensTexto.add(dose.isEmpty ? item.medicamento.nome : '${item.medicamento.nome} ($dose)');
    }
    final lista = itensTexto.length == 1
        ? itensTexto.single
        : '${itensTexto.take(itensTexto.length - 1).join(', ')} e ${itensTexto.last}';
    return '$lista às $h:$m';
  }

  /// Id determinística do grupo (data + horário) — base das cadeias de notificação.
  /// Compactada para caber com folga em inteiro 32-bit com sinal mesmo após `* 100 + 12`.
  static int calcularBaseId(String dataIso, TimeOfDay horario) {
    final ano = int.parse(dataIso.substring(0, 4)) % 10;
    final mes = int.parse(dataIso.substring(5, 7));
    final dia = int.parse(dataIso.substring(8, 10));
    final diaSerial = ano * 372 + (mes - 1) * 31 + (dia - 1); // 0..3719
    final minutos = horario.hour * 60 + horario.minute; // 0..1439
    return (diaSerial + 1) * 1440 + minutos; // máx ~5.358.239; *100 + 12 <= 535.823.912 (< 2^31 - 1)
  }

  /// Id determinística do grupo (data + horário) — base das cadeias de notificação.
  int get baseId => calcularBaseId(dataIso, horario);

  @override
  List<Object?> get props => [dataIso, horario, noPassado, itens];
}

/// Motor puro de agendamento de alarmes (contracts/alarme-contract.md §1).
class AlarmeCalculator {
  const AlarmeCalculator._();

  /// Todos os grupos de dose do [dia], ordenados por horário. Agrupa por
  /// horário os medicamentos ativos ([Medicamento.estaAtivoNaData]) e as doses
  /// extras pendentes. Grupos com doses tomadas/puladas/silenciadas continuam
  /// presentes (com `deveAlertar == false`) para permitir o cancelamento das
  /// cadeias pré-agendadas (FR-002/FR-010).
  static List<DisparoAlarme> disparosDoDia({
    required DateTime dia,
    required List<Medicamento> medicamentos,
    required List<RegistroDose> registrosDoDia,
    DateTime? agora,
  }) {
    final agoraEfetivo = agora ?? DateTime.now();
    final dataIso = formatarDataIso(dia);

    final Map<String, RegistroDose> agendadosPorId = {
      for (final r in registrosDoDia)
        if (!r.extra) r.id: r,
    };
    final extrasPendentes = registrosDoDia
        .where((r) => r.extra && r.status == StatusDose.pendente)
        .toList();

    final Map<int, List<ItemDoseDia>> mapa = {};
    for (final med in medicamentos) {
      if (!med.estaAtivoNaData(dia)) continue;

      for (final horario in med.horarios) {
        final id = RegistroDose.gerarIdAgendado(dataIso, med.id, horario);
        final registro = agendadosPorId[id];
        final item = ItemDoseDia(
          medicamento: med,
          horario: horario,
          status: registro?.status ?? StatusDose.pendente,
          silenciada: registro?.silenciada ?? false,
          registroId: registro?.id,
          extra: false,
        );
        (mapa[horario.hour * 60 + horario.minute] ??= []).add(item);
      }

      // Doses extras pendentes deste medicamento entram no horário delas.
      for (final r in extrasPendentes.where((r) => r.medicamentoId == med.id)) {
        final item = ItemDoseDia(
          medicamento: med,
          horario: r.horario,
          status: r.status,
          registroId: r.id,
          extra: true,
        );
        (mapa[r.horario.hour * 60 + r.horario.minute] ??= []).add(item);
      }
    }

    final chaves = mapa.keys.toList()..sort();
    final disparos = <DisparoAlarme>[];
    for (final chave in chaves) {
      final horario = TimeOfDay(hour: chave ~/ 60, minute: chave % 60);
      final disparo = DateTime(dia.year, dia.month, dia.day, horario.hour, horario.minute);
      disparos.add(
        DisparoAlarme(
          dataIso: dataIso,
          horario: horario,
          itens: mapa[chave]!,
          noPassado: disparo.isBefore(agoraEfetivo),
        ),
      );
    }
    return disparos;
  }

  /// Horários dos re-toques de background: [disparo] +5, +10 ... [maxRodadas]×5 min.
  static List<DateTime> proximosReToques({
    required DateTime disparo,
    int maxRodadas = 12,
  }) {
    return [
      for (var i = 1; i <= maxRodadas; i++) disparo.add(Duration(minutes: 5 * i)),
    ];
  }
}
