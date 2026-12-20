part of 'doses_bloc.dart';

enum DosesStatus { loading, success, failure }

class DosesState extends Equatable {
  final DosesStatus status;
  final DateTime dataSelecionada;
  final List<GrupoHorarioDoses> gruposHorario;
  final List<ItemDoseDia> dosesExtras;
  final List<Medicamento> medicamentosDisponiveis;
  final List<AlertaEstoqueBaixo> alertasEstoque;
  final String? errorMessage;

  const DosesState({
    this.status = DosesStatus.loading,
    required this.dataSelecionada,
    this.gruposHorario = const [],
    this.dosesExtras = const [],
    this.medicamentosDisponiveis = const [],
    this.alertasEstoque = const [],
    this.errorMessage,
  });

  bool get semDosesAgendadas => gruposHorario.isEmpty;

  /// Retorna uma dose já tomada do mesmo [medicamento] no mesmo horário ou turno.
  ItemDoseDia? encontrarDoseDupla(Medicamento medicamento, TimeOfDay horario) {
    for (final grupo in gruposHorario) {
      for (final item in grupo.itens) {
        if (item.isTomada &&
            item.medicamento.id == medicamento.id &&
            mesmoHorarioOuTurno(item.horario, horario)) {
          return item;
        }
      }
    }
    for (final extra in dosesExtras) {
      if (extra.isTomada &&
          extra.medicamento.id == medicamento.id &&
          mesmoHorarioOuTurno(extra.horario, horario)) {
        return extra;
      }
    }
    return null;
  }

  DosesState copyWith({
    DosesStatus? status,
    DateTime? dataSelecionada,
    List<GrupoHorarioDoses>? gruposHorario,
    List<ItemDoseDia>? dosesExtras,
    List<Medicamento>? medicamentosDisponiveis,
    List<AlertaEstoqueBaixo>? alertasEstoque,
    String? errorMessage,
  }) {
    return DosesState(
      status: status ?? this.status,
      dataSelecionada: dataSelecionada ?? this.dataSelecionada,
      gruposHorario: gruposHorario ?? this.gruposHorario,
      dosesExtras: dosesExtras ?? this.dosesExtras,
      medicamentosDisponiveis: medicamentosDisponiveis ?? this.medicamentosDisponiveis,
      alertasEstoque: alertasEstoque ?? this.alertasEstoque,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        dataSelecionada,
        gruposHorario,
        dosesExtras,
        medicamentosDisponiveis,
        alertasEstoque,
        errorMessage,
      ];
}
