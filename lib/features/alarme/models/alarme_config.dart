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

  /// Tempo de adiamento (snooze) em minutos. Valores aceitos: 5, 10, 15, 30.
  final int minutosAdiamento;

  /// Controle de vibração do alarme.
  final bool vibracaoHabilitada;

  /// Permite tentar furar o modo "Não Perturbe" / silencioso (alertas críticos).
  final bool alertasCriticos;

  const AlarmeConfig({
    this.som = somAlarmePadrao,
    this.habilitado = true,
    this.minutosAdiamento = 15,
    this.vibracaoHabilitada = true,
    this.alertasCriticos = false,
  });

  /// Normaliza sons desconhecidos (banco antigo/corrompido) para o padrão.
  AlarmeConfig get normalizada => sonsAlarmeDisponiveis.contains(som)
      ? this
      : copyWith(som: somAlarmePadrao);

  /// Cópia com campos alterados.
  AlarmeConfig copyWith({
    String? som,
    bool? habilitado,
    int? minutosAdiamento,
    bool? vibracaoHabilitada,
    bool? alertasCriticos,
  }) {
    return AlarmeConfig(
      som: som ?? this.som,
      habilitado: habilitado ?? this.habilitado,
      minutosAdiamento: minutosAdiamento ?? this.minutosAdiamento,
      vibracaoHabilitada: vibracaoHabilitada ?? this.vibracaoHabilitada,
      alertasCriticos: alertasCriticos ?? this.alertasCriticos,
    );
  }

  Map<String, dynamic> toMap() => {
        'som': som,
        'habilitado': habilitado ? 1 : 0,
        'minutos_adiamento': minutosAdiamento,
        'vibracao_habilitada': vibracaoHabilitada ? 1 : 0,
        'alertas_criticos': alertasCriticos ? 1 : 0,
      };

  factory AlarmeConfig.fromMap(Map<String, dynamic> map) => AlarmeConfig(
        som: map['som'] as String? ?? somAlarmePadrao,
        habilitado: ((map['habilitado'] as int?) ?? 1) == 1,
        minutosAdiamento: (map['minutos_adiamento'] as int?) ?? 15,
        vibracaoHabilitada: ((map['vibracao_habilitada'] as int?) ?? 1) == 1,
        alertasCriticos: ((map['alertas_criticos'] as int?) ?? 0) == 1,
      );

  @override
  List<Object?> get props => [
        som,
        habilitado,
        minutosAdiamento,
        vibracaoHabilitada,
        alertasCriticos,
      ];
}