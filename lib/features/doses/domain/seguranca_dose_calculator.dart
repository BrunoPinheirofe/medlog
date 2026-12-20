import 'package:material_ui/material_ui.dart';

import '../../medicamentos/domain/schedule_calculator.dart';

/// Horário de corte padrão para aviso de medicamento estimulante à noite (17:00).
const TimeOfDay horarioCorteEstimulantePadrao = TimeOfDay(hour: 17, minute: 0);

/// Retorna o turno correspondente ao [horario] (`manha`, `tarde` ou `noite`).
String turnoDoHorario(TimeOfDay horario) {
  if (horario.hour >= 5 && horario.hour < 12) return 'manha';
  if (horario.hour >= 12 && horario.hour < 18) return 'tarde';
  return 'noite';
}

/// Verifica se dois horários pertencem ao mesmo horário exato ou ao mesmo turno.
bool mesmoHorarioOuTurno(TimeOfDay a, TimeOfDay b) {
  if (a.hour == b.hour && a.minute == b.minute) return true;
  return turnoDoHorario(a) == turnoDoHorario(b);
}

/// Formata a hora em que a dose foi registrada (`HH:mm`).
///
/// Usa [registradoEm] quando for um timestamp real (epoch em ms > 1 dia);
/// caso contrário (ex.: IDs sequenciais de testes), usa [horarioFallback].
String formatarHoraRegistroDose({
  required int? registradoEm,
  required TimeOfDay horarioFallback,
}) {
  const umDiaMs = 86400000;
  if (registradoEm != null && registradoEm > umDiaMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(registradoEm);
    return ScheduleCalculator.formatar(TimeOfDay(hour: dt.hour, minute: dt.minute));
  }
  return ScheduleCalculator.formatar(horarioFallback);
}

/// Mensagem padrão de alerta de dose dupla (História 2.2 do PRD).
String mensagemAlertaDoseDupla(String horarioTexto) {
  return 'Você já registrou esta dose hoje às $horarioTexto! Tem certeza?';
}

/// Mensagem padrão de alerta para medicamento estimulante após o corte (História 2.4).
const String mensagemAlertaEstimulante =
    'Tomar este medicamento agora pode atrapalhar seu sono. Tem certeza?';

/// Indica se [horarioAtual] é igual ou posterior ao [horarioCorte] (padrão 17:00).
bool eHorarioTardioParaEstimulante(
  TimeOfDay horarioAtual, {
  TimeOfDay horarioCorte = horarioCorteEstimulantePadrao,
}) {
  final atualMin = horarioAtual.hour * 60 + horarioAtual.minute;
  final corteMin = horarioCorte.hour * 60 + horarioCorte.minute;
  return atualMin >= corteMin;
}
