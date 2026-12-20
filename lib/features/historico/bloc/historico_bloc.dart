import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../checkin/models/checkin.dart';
import '../../checkin/repositories/checkin_repository.dart';
import '../../checkin/repositories/checkin_repository_sqflite.dart';
import '../../doses/models/registro_dose.dart';
import '../../doses/repositories/dose_repository.dart';
import '../../doses/repositories/dose_repository_sqflite.dart';
import '../../medicamentos/models/medicamento.dart';
import '../../medicamentos/repositories/medicamento_repository.dart';
import '../../medicamentos/repositories/medicamento_repository_sqflite.dart';

part 'historico_event.dart';
part 'historico_state.dart';

/// Combina doses registradas (tomadas/puladas) e check-ins em uma linha do tempo
/// simples, em ordem cronológica reversa (História 4 do MVP).
class HistoricoBloc extends Bloc<HistoricoEvent, HistoricoState> {
  HistoricoBloc({
    MedicamentoRepository? medicamentoRepository,
    DoseRepository? doseRepository,
    CheckinRepository? checkinRepository,
    DateTime Function()? relogioHoje,
  })  : _medicamentoRepository = medicamentoRepository ?? MedicamentoRepositorySqflite(),
        _doseRepository = doseRepository ?? DoseRepositorySqflite(),
        _checkinRepository = checkinRepository ?? CheckinRepositorySqflite(),
        _relogioHoje = relogioHoje ?? DateTime.now,
        super(const HistoricoState()) {
    on<LoadHistorico>((event, emit) async {
      emit(state.copyWith(status: HistoricoStatus.loading, errorMessage: null));
      try {
        final agora = _relogioHoje();
        final fim = DateTime(agora.year, agora.month, agora.day);
        final inicio = fim.subtract(Duration(days: event.diasJanela));
        final inicioIso = formatarDataIso(inicio);
        final fimIso = formatarDataIso(fim);

        final medicamentos = await _medicamentoRepository.getAll();
        final registros = await _doseRepository.getPeriodo(inicioIso, fimIso);
        final checkins = await _checkinRepository.getPeriodo(inicioIso, fimIso);

        final Map<String, Medicamento> medPorId = {
          for (final m in medicamentos) m.id: m,
        };

        final Map<String, List<DoseHistoricoItem>> dosesPorDia = {};
        for (final reg in registros) {
          if (reg.status == StatusDose.pendente) continue;
          final nome = medPorId[reg.medicamentoId]?.nome ?? 'Medicamento';
          (dosesPorDia[reg.data] ??= []).add(
            DoseHistoricoItem(registro: reg, nomeMedicamento: nome),
          );
        }

        final Map<String, Checkin> checkinPorDia = {
          for (final c in checkins)
            if (c.temAlgumRegistro) c.data: c,
        };

        final datas = <String>{...dosesPorDia.keys, ...checkinPorDia.keys}.toList()
          ..sort((a, b) => b.compareTo(a));

        final dias = [
          for (final dataIso in datas)
            DiaHistorico(
              dataIso: dataIso,
              data: _parseDataIso(dataIso),
              doses: dosesPorDia[dataIso] ?? const [],
              checkin: checkinPorDia[dataIso],
            ),
        ];

        emit(state.copyWith(
          status: HistoricoStatus.success,
          dias: dias,
          errorMessage: null,
        ));
      } catch (_) {
        emit(state.copyWith(
          status: HistoricoStatus.failure,
          errorMessage: 'Não foi possível carregar seu histórico agora.',
        ));
      }
    });
  }

  final MedicamentoRepository _medicamentoRepository;
  final DoseRepository _doseRepository;
  final CheckinRepository _checkinRepository;
  final DateTime Function() _relogioHoje;

  static DateTime _parseDataIso(String dataIso) {
    final partes = dataIso.split('-');
    return DateTime(
      int.parse(partes[0]),
      int.parse(partes[1]),
      int.parse(partes[2]),
    );
  }
}
