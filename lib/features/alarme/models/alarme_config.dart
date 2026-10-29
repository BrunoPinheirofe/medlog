import 'package:equatable/equatable.dart';

/// Ids dos sons gentis embutidos em `assets/sounds/`.
const List<String> sonsAlarmeDisponiveis = ['padrao', 'suave', 'sino'];

const String somAlarmePadrao = 'padrao';

/// Configurações locais do alarme de medicamentos (linha única no banco).
class AlarmeConfig extends Equatable {
  /// Id do som embutido selecionado (`assets/sounds/<som>.wav`).
  final String som;

  /// Alarme sonoro ativado; `false` mantém apenas a notificação silenciosa.
  final bool habilitado;

  const AlarmeConfig({
    this.som = somAlarmePadrao,
    this.habilitado = true,
  });

  /// Normaliza sons desconhecidos (banco antigo/corrompido) para o padrão.
  AlarmeConfig get normalizada => sonsAlarmeDisponiveis.contains(som)
      ? this
      : const AlarmeConfig(habilitado: true);

  /// Cópia com campos alterados.
  AlarmeConfig copyWith({String? som, bool? habilitado}) {
    return AlarmeConfig(
      som: som ?? this.som,
      habilitado: habilitado ?? this.habilitado,
    );
  }

  @override
  List<Object?> get props => [som, habilitado];
}
