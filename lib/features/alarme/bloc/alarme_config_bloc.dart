import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/services/alarme_scheduler.dart';
import '../models/alarme_config.dart';
import '../repositories/alarme_config_repository.dart';
import '../repositories/alarme_config_repository_sqflite.dart';

part 'alarme_config_event.dart';
part 'alarme_config_state.dart';

/// Bloc das configurações do alarme (US3): carrega, liga/desliga e troca som
/// persistindo no repositório; erro degrada sem crash (mantém config anterior).
class AlarmeConfigBloc extends Bloc<AlarmeConfigEvent, AlarmeConfigState> {
  AlarmeConfigBloc({
    AlarmeConfigRepository? repositorio,
    this.scheduler,
  })  : _repositorio = repositorio ?? AlarmeConfigRepositorySqflite(),
        super(const AlarmeConfigState()) {
    on<CarregarConfig>((event, emit) async {
      if (state.status == AlarmeConfigStatus.carregando) return;
      emit(state.copyWith(status: AlarmeConfigStatus.carregando));
      try {
        final config = await _repositorio.carregar();
        emit(state.copyWith(status: AlarmeConfigStatus.carregado, config: config));
      } catch (e) {
        emit(state.copyWith(
          status: AlarmeConfigStatus.erro,
          erro: 'Não foi possível ler as configurações do alarme.',
        ));
      }
    });

    on<AlternarSom>((event, emit) async {
      await _salvar(state.config.copyWith(habilitado: !state.config.habilitado), emit);
    });

    on<AlterarSom>((event, emit) async {
      await _salvar(state.config.copyWith(som: event.som), emit);
    });

    on<AlterarMinutosAdiamento>((event, emit) async {
      await _salvar(
        state.config.copyWith(minutosAdiamento: event.minutos),
        emit,
      );
    });

    on<AlternarVibracao>((event, emit) async {
      await _salvar(
        state.config.copyWith(vibracaoHabilitada: !state.config.vibracaoHabilitada),
        emit,
      );
    });

    on<AlternarAlertasCriticos>((event, emit) async {
      await _salvar(
        state.config.copyWith(alertasCriticos: !state.config.alertasCriticos),
        emit,
      );
    });
  }

  final AlarmeConfigRepository _repositorio;
  final AlarmeScheduler? scheduler;

  Future<void> _salvar(
    AlarmeConfig config,
    Emitter<AlarmeConfigState> emit,
  ) async {
    try {
      await _repositorio.salvar(config);
      unawaited(scheduler?.reagendarHoje(configOverride: config));
      emit(state.copyWith(status: AlarmeConfigStatus.carregado, config: config));
    } catch (e) {
      emit(state.copyWith(
        status: AlarmeConfigStatus.erro,
        erro: 'Não foi possível salvar a configuração do alarme.',
      ));
    }
  }
}
