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

/// Altera o tempo de adiamento do alarme.
class AlterarMinutosAdiamento extends AlarmeConfigEvent {
  const AlterarMinutosAdiamento(this.minutos);

  final int minutos;

  @override
  List<Object?> get props => [minutos];
}

/// Alterna o estado da vibração do alarme.
class AlternarVibracao extends AlarmeConfigEvent {
  const AlternarVibracao();
}

/// Alterna a opção de alertas críticos (furar modo "Não Perturbe").
class AlternarAlertasCriticos extends AlarmeConfigEvent {
  const AlternarAlertasCriticos();
}
