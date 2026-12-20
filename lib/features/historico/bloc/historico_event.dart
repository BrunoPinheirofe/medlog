part of 'historico_bloc.dart';

abstract class HistoricoEvent extends Equatable {
  const HistoricoEvent();

  @override
  List<Object?> get props => [];
}

class LoadHistorico extends HistoricoEvent {
  const LoadHistorico({this.diasJanela = 30});

  final int diasJanela;

  @override
  List<Object?> get props => [diasJanela];
}
