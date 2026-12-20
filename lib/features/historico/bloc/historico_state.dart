part of 'historico_bloc.dart';

enum HistoricoStatus { loading, success, failure }

class DoseHistoricoItem extends Equatable {
  const DoseHistoricoItem({
    required this.registro,
    required this.nomeMedicamento,
  });

  final RegistroDose registro;
  final String nomeMedicamento;

  @override
  List<Object?> get props => [registro, nomeMedicamento];
}

class DiaHistorico extends Equatable {
  const DiaHistorico({
    required this.dataIso,
    required this.data,
    required this.doses,
    this.checkin,
  });

  final String dataIso;
  final DateTime data;
  final List<DoseHistoricoItem> doses;
  final Checkin? checkin;

  int get totalTomadas =>
      doses.where((d) => d.registro.status == StatusDose.tomada).length;

  int get totalPuladas =>
      doses.where((d) => d.registro.status == StatusDose.pulada).length;

  @override
  List<Object?> get props => [dataIso, data, doses, checkin];
}

class HistoricoState extends Equatable {
  const HistoricoState({
    this.status = HistoricoStatus.loading,
    this.dias = const [],
    this.errorMessage,
  });

  final HistoricoStatus status;
  final List<DiaHistorico> dias;
  final String? errorMessage;

  HistoricoState copyWith({
    HistoricoStatus? status,
    List<DiaHistorico>? dias,
    String? errorMessage,
  }) {
    return HistoricoState(
      status: status ?? this.status,
      dias: dias ?? this.dias,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, dias, errorMessage];
}
