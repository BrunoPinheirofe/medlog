import 'package:equatable/equatable.dart';

import '../models/checkin.dart';

enum CheckinStatus {
  inicial,
  carregando,
  pronto,
  salvando,
  salvoSucesso,
  falha,
}

class CheckinState extends Equatable {
  final CheckinStatus status;
  final DateTime dataSelecionada;
  final Checkin checkin;
  final bool houveAlteracoes;
  final String? mensagemErro;
  final String? mensagemSucesso;

  const CheckinState({
    required this.status,
    required this.dataSelecionada,
    required this.checkin,
    this.houveAlteracoes = false,
    this.mensagemErro,
    this.mensagemSucesso,
  });

  factory CheckinState.inicial(DateTime data) {
    final dataNormalizada = DateTime(data.year, data.month, data.day);
    final y = dataNormalizada.year.toString().padLeft(4, '0');
    final m = dataNormalizada.month.toString().padLeft(2, '0');
    final d = dataNormalizada.day.toString().padLeft(2, '0');
    final dataIso = '$y-$m-$d';

    return CheckinState(
      status: CheckinStatus.inicial,
      dataSelecionada: dataNormalizada,
      checkin: Checkin.vazio(dataIso),
      houveAlteracoes: false,
    );
  }

  CheckinState copyWith({
    CheckinStatus? status,
    DateTime? dataSelecionada,
    Checkin? checkin,
    bool? houveAlteracoes,
    String? Function()? mensagemErro,
    String? Function()? mensagemSucesso,
  }) {
    return CheckinState(
      status: status ?? this.status,
      dataSelecionada: dataSelecionada ?? this.dataSelecionada,
      checkin: checkin ?? this.checkin,
      houveAlteracoes: houveAlteracoes ?? this.houveAlteracoes,
      mensagemErro: mensagemErro != null ? mensagemErro() : this.mensagemErro,
      mensagemSucesso: mensagemSucesso != null ? mensagemSucesso() : this.mensagemSucesso,
    );
  }

  @override
  List<Object?> get props => [
        status,
        dataSelecionada,
        checkin,
        houveAlteracoes,
        mensagemErro,
        mensagemSucesso,
      ];
}
