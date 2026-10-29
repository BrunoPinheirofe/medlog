part of 'alarme_config_bloc.dart';

abstract class AlarmeConfigEvent extends Equatable {
  const AlarmeConfigEvent();

  @override
  List<Object?> get props => [];
}

/// Carrega as configurações atuais.
class CarregarConfig extends AlarmeConfigEvent {
  const CarregarConfig();
}

/// Liga/desliga o alarme sonoro (interruptor).
class AlternarSom extends AlarmeConfigEvent {
  const AlternarSom();
}

/// Seleciona o som do alarme entre os disponíveis.
class AlterarSom extends AlarmeConfigEvent {
  const AlterarSom(this.som);

  final String som;

  @override
  List<Object?> get props => [som];
}
