part of 'alarme_config_bloc.dart';

/// Estados das configurações do alarme: config + status (gentil, sem culpa).
class AlarmeConfigState extends Equatable {
  const AlarmeConfigState({
    this.config = const AlarmeConfig(),
    this.status = AlarmeConfigStatus.inicial,
    this.erro,
  });

  final AlarmeConfig config;
  final AlarmeConfigStatus status;
  final String? erro;

  AlarmeConfigState copyWith({
    AlarmeConfig? config,
    AlarmeConfigStatus? status,
    String? erro,
    bool limparErro = false,
  }) {
    return AlarmeConfigState(
      config: config ?? this.config,
      status: status ?? this.status,
      erro: limparErro ? null : (erro ?? this.erro),
    );
  }

  @override
  List<Object?> get props => [config, status, erro];
}

enum AlarmeConfigStatus { inicial, carregando, carregado, erro }
