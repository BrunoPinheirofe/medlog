import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/checkin.dart';
import '../models/efeito_colateral.dart';
import '../repositories/checkin_repository.dart';
import '../repositories/checkin_repository_sqflite.dart';
import 'checkin_event.dart';
import 'checkin_state.dart';

class CheckinBloc extends Bloc<CheckinEvent, CheckinState> {
  CheckinBloc({
    CheckinRepository? repository,
    DateTime? dataInicial,
  })  : _repository = repository ?? CheckinRepositorySqflite(),
        super(CheckinState.inicial(dataInicial ?? DateTime.now())) {
    on<CarregarCheckin>(_onCarregarCheckin);
    on<MudarDataCheckin>(_onMudarDataCheckin);
    on<AlterarHumor>(_onAlterarHumor);
    on<AlterarAnsiedade>(_onAlterarAnsiedade);
    on<AlterarFoco>(_onAlterarFoco);
    on<AlterarEnergia>(_onAlterarEnergia);
    on<AlterarQualidadeSono>(_onAlterarQualidadeSono);
    on<AlternarEfeitoColateral>(_onAlternarEfeitoColateral);
    on<RemoverEfeitoColateral>(_onRemoverEfeitoColateral);
    on<AlterarNotas>(_onAlterarNotas);
    on<SalvarCheckin>(_onSalvarCheckin);
  }

  final CheckinRepository _repository;

  static String _formatarIso(DateTime data) {
    final y = data.year.toString().padLeft(4, '0');
    final m = data.month.toString().padLeft(2, '0');
    final d = data.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _onCarregarCheckin(
    CarregarCheckin event,
    Emitter<CheckinState> emit,
  ) async {
    final dataIso = _formatarIso(event.data);
    emit(state.copyWith(
      status: CheckinStatus.carregando,
      dataSelecionada: event.data,
      mensagemErro: () => null,
      mensagemSucesso: () => null,
    ));

    try {
      final existente = await _repository.getByData(dataIso);
      emit(state.copyWith(
        status: CheckinStatus.pronto,
        checkin: existente ?? Checkin.vazio(dataIso),
        houveAlteracoes: false,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CheckinStatus.falha,
        mensagemErro: () => 'Erro ao carregar check-in: $e',
      ));
    }
  }

  Future<void> _onMudarDataCheckin(
    MudarDataCheckin event,
    Emitter<CheckinState> emit,
  ) async {
    await _onCarregarCheckin(CarregarCheckin(event.novaData), emit);
  }

  void _onAlterarHumor(AlterarHumor event, Emitter<CheckinState> emit) {
    final atual = state.checkin.humor;
    final novo = (atual == event.valor) ? null : event.valor;
    emit(state.copyWith(
      checkin: state.checkin.copyWith(humor: () => novo),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlterarAnsiedade(AlterarAnsiedade event, Emitter<CheckinState> emit) {
    final atual = state.checkin.ansiedade;
    final novo = (atual == event.valor) ? null : event.valor;
    emit(state.copyWith(
      checkin: state.checkin.copyWith(ansiedade: () => novo),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlterarFoco(AlterarFoco event, Emitter<CheckinState> emit) {
    final atual = state.checkin.foco;
    final novo = (atual == event.valor) ? null : event.valor;
    emit(state.copyWith(
      checkin: state.checkin.copyWith(foco: () => novo),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlterarEnergia(AlterarEnergia event, Emitter<CheckinState> emit) {
    final atual = state.checkin.energia;
    final novo = (atual == event.valor) ? null : event.valor;
    emit(state.copyWith(
      checkin: state.checkin.copyWith(energia: () => novo),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlterarQualidadeSono(
    AlterarQualidadeSono event,
    Emitter<CheckinState> emit,
  ) {
    final atual = state.checkin.qualidadeSono;
    final novo = (atual == event.valor) ? null : event.valor;
    emit(state.copyWith(
      checkin: state.checkin.copyWith(qualidadeSono: () => novo),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlternarEfeitoColateral(
    AlternarEfeitoColateral event,
    Emitter<CheckinState> emit,
  ) {
    final lista = List<EfeitoColateral>.from(state.checkin.efeitosColaterais);
    final idx = lista.indexWhere((e) => e.nome.toLowerCase() == event.nome.toLowerCase());

    if (idx >= 0) {
      lista[idx] = lista[idx].copyWith(intensidade: event.intensidade);
    } else {
      lista.add(EfeitoColateral(
        id: '${state.checkin.id}_${event.nome.toLowerCase().replaceAll(' ', '_')}',
        checkinId: state.checkin.id,
        nome: event.nome,
        intensidade: event.intensidade,
      ));
    }

    emit(state.copyWith(
      checkin: state.checkin.copyWith(efeitosColaterais: lista),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onRemoverEfeitoColateral(
    RemoverEfeitoColateral event,
    Emitter<CheckinState> emit,
  ) {
    final lista = state.checkin.efeitosColaterais
        .where((e) => e.nome.toLowerCase() != event.nome.toLowerCase())
        .toList();

    emit(state.copyWith(
      checkin: state.checkin.copyWith(efeitosColaterais: lista),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  void _onAlterarNotas(AlterarNotas event, Emitter<CheckinState> emit) {
    emit(state.copyWith(
      checkin: state.checkin.copyWith(notas: () => event.notas),
      houveAlteracoes: true,
      status: CheckinStatus.pronto,
      mensagemSucesso: () => null,
    ));
  }

  Future<void> _onSalvarCheckin(
    SalvarCheckin event,
    Emitter<CheckinState> emit,
  ) async {
    emit(state.copyWith(status: CheckinStatus.salvando));
    final agora = DateTime.now().millisecondsSinceEpoch;
    final paraSalvar = state.checkin.copyWith(
      atualizadoEm: agora,
    );

    try {
      await _repository.save(paraSalvar);
      emit(state.copyWith(
        status: CheckinStatus.salvoSucesso,
        checkin: paraSalvar,
        houveAlteracoes: false,
        mensagemSucesso: () => 'Check-in salvo com sucesso!',
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CheckinStatus.falha,
        mensagemErro: () => 'Erro ao salvar check-in: $e',
      ));
    }
  }
}
