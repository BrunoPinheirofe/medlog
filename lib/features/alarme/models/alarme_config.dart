import 'package:equatable/equatable.dart';

/// Ids dos sons gentis embutidos em `assets/sounds/`.
const List<String> sonsAlarmeDisponiveis = ['padrao', 'suave', 'sino'];

const String somAlarmePadrao = 'padrao';
const String horarioCorteEstimulantePadrao = '17:00';

/// Configurações locais do alarme de medicamentos e preferências de alerta (linha única no banco).
class AlarmeConfig extends Equatable {
  /// Id do som embutido selecionado (`assets/sounds/<som>.wav`).
  final String som;

  /// Alarme sonoro ativado; `false` mantém apenas a notificação silenciosa.
  final bool habilitado;

  /// Tempo de adiamento (snooze) em minutos. Valores aceitos: 5, 10, 15, 30.
  final int minutosAdiamento;

  /// Controle de vibração do alarme.
  final bool vibracaoHabilitada;

  /// Horário de corte (`HH:mm`) para exibir aviso ao tomar medicamento estimulante.
  final String horarioCorteEstimulante;

  /// Preferência de Alertas Críticos (tentar furar Não Perturbe quando suportado).
  final bool alertasCriticosHabilitado;

  const AlarmeConfig({
    this.som = somAlarmePadrao,
    this.habilitado = true,
    this.minutosAdiamento = 15,
    this.vibracaoHabilitada = true,
    this.horarioCorteEstimulante = horarioCorteEstimulantePadrao,
    this.alertasCriticosHabilitado = false,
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
    String? horarioCorteEstimulante,
    bool? alertasCriticosHabilitado,
  }) {
    return AlarmeConfig(
      som: som ?? this.som,
      habilitado: habilitado ?? this.habilitado,
      minutosAdiamento: minutosAdiamento ?? this.minutosAdiamento,
      vibracaoHabilitada: vibracaoHabilitada ?? this.vibracaoHabilitada,
      horarioCorteEstimulante: horarioCorteEstimulante ?? this.horarioCorteEstimulante,
      alertasCriticosHabilitado: alertasCriticosHabilitado ?? this.alertasCriticosHabilitado,
    );
  }

  Map<String, dynamic> toMap() => {
        'som': som,
        'habilitado': habilitado ? 1 : 0,
        'minutos_adiamento': minutosAdiamento,
        'vibracao_habilitada': vibracaoHabilitada ? 1 : 0,
        'horario_corte_estimulante': horarioCorteEstimulante,
        'alertas_criticos_habilitado': alertasCriticosHabilitado ? 1 : 0,
      };

  factory AlarmeConfig.fromMap(Map<String, dynamic> map) => AlarmeConfig(
        som: map['som'] as String? ?? somAlarmePadrao,
        habilitado: ((map['habilitado'] as int?) ?? 1) == 1,
        minutosAdiamento: (map['minutos_adiamento'] as int?) ?? 15,
        vibracaoHabilitada: ((map['vibracao_habilitada'] as int?) ?? 1) == 1,
        horarioCorteEstimulante:
            (map['horario_corte_estimulante'] as String?) ?? horarioCorteEstimulantePadrao,
        alertasCriticosHabilitado: ((map['alertas_criticos_habilitado'] as int?) ?? 0) == 1,
      );

  @override
  List<Object?> get props => [
        som,
        habilitado,
        minutosAdiamento,
        vibracaoHabilitada,
        horarioCorteEstimulante,
        alertasCriticosHabilitado,
      ];
}
