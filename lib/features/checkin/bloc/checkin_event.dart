import 'package:equatable/equatable.dart';

import '../models/efeito_colateral.dart';

abstract class CheckinEvent extends Equatable {
  const CheckinEvent();

  @override
  List<Object?> get props => [];
}

class CarregarCheckin extends CheckinEvent {
  final DateTime data;

  const CarregarCheckin(this.data);

  @override
  List<Object?> get props => [data];
}

class MudarDataCheckin extends CheckinEvent {
  final DateTime novaData;

  const MudarDataCheckin(this.novaData);

  @override
  List<Object?> get props => [novaData];
}

class AlterarHumor extends CheckinEvent {
  final int? valor;

  const AlterarHumor(this.valor);

  @override
  List<Object?> get props => [valor];
}

class AlterarAnsiedade extends CheckinEvent {
  final int? valor;

  const AlterarAnsiedade(this.valor);

  @override
  List<Object?> get props => [valor];
}

class AlterarFoco extends CheckinEvent {
  final int? valor;

  const AlterarFoco(this.valor);

  @override
  List<Object?> get props => [valor];
}

class AlterarEnergia extends CheckinEvent {
  final int? valor;

  const AlterarEnergia(this.valor);

  @override
  List<Object?> get props => [valor];
}

class AlterarQualidadeSono extends CheckinEvent {
  final int? valor;

  const AlterarQualidadeSono(this.valor);

  @override
  List<Object?> get props => [valor];
}

class AlternarEfeitoColateral extends CheckinEvent {
  final String nome;
  final IntensidadeEfeitoColateral intensidade;

  const AlternarEfeitoColateral({
    required this.nome,
    required this.intensidade,
  });

  @override
  List<Object?> get props => [nome, intensidade];
}

class RemoverEfeitoColateral extends CheckinEvent {
  final String nome;

  const RemoverEfeitoColateral(this.nome);

  @override
  List<Object?> get props => [nome];
}

class AlterarNotas extends CheckinEvent {
  final String notas;

  const AlterarNotas(this.notas);

  @override
  List<Object?> get props => [notas];
}

class SalvarCheckin extends CheckinEvent {
  const SalvarCheckin();
}
