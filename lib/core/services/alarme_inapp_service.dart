import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/alarme/domain/alarme_calculator.dart';
import '../../features/alarme/models/alarme_config.dart';
import '../../features/alarme/repositories/alarme_config_repository.dart';
import '../../features/alarme/repositories/alarme_config_repository_sqflite.dart';
import '../../features/doses/models/registro_dose.dart';
import '../../features/doses/repositories/dose_repository.dart';
import '../../features/doses/repositories/dose_repository_sqflite.dart';
import '../../features/medicamentos/repositories/medicamento_repository.dart';
import '../../features/medicamentos/repositories/medicamento_repository_sqflite.dart';
import 'alarme_scheduler.dart';

/// Caminho in-app do alarme (app em primeiro plano, FR-015):
/// vigia a agenda e publica o disparo corrente para a UI (tela `/alarme`),
/// com o ciclo sem limite (60 s de som + re-toque a cada 5 min, FR-014)
/// controlado pela própria tela de alarme.
class AlarmeInappService extends ChangeNotifier {
  AlarmeInappService({
    MedicamentoRepository? medicamentoRepository,
    DoseRepository? doseRepository,
    AlarmeConfigRepository? alarmeConfigRepository,
    AlarmeScheduler? scheduler,
    this.toleranciaAtraso = const Duration(minutes: 2),
  })  : _medicamentoRepository = medicamentoRepository ?? MedicamentoRepositorySqflite(),
        _doseRepository = doseRepository ?? DoseRepositorySqflite(),
        _alarmeConfigRepository = alarmeConfigRepository ?? AlarmeConfigRepositorySqflite(),
        _scheduler = scheduler ?? AlarmeScheduler.instance;

  static final AlarmeInappService instance = AlarmeInappService();

  final MedicamentoRepository _medicamentoRepository;
  final DoseRepository _doseRepository;
  final AlarmeConfigRepository _alarmeConfigRepository;
  final AlarmeScheduler _scheduler;

  /// Janela depois do horário em que o disparo ainda dispara in-app (SC-002).
  final Duration toleranciaAtraso;

  Timer? _timer;
  final Set<String> _disparadosHoje = {};

  /// Grupo tocando agora (a UI observe() e abre a rota `/alarme`).
  DisparoAlarme? get disparoAtivo => _disparoAtivo;
  DisparoAlarme? _disparoAtivo;

  AlarmeConfig get configAtual => _configAtual;
  AlarmeConfig _configAtual = const AlarmeConfig();

  Duration intervaloTick = const Duration(seconds: 30);

  void iniciar() {
    _timer ??= Timer.periodic(intervaloTick, (_) => verificarAgora());
  }

  void parar() {
    _timer?.cancel();
    _timer = null;
  }

  /// Verifica se há disparo vencido agora; usado pelo Timer e testável direto.
  Future<void> verificarAgora({DateTime? agora}) async {
    final agoraEfetivo = agora ?? DateTime.now();
    final hoje = DateTime(agoraEfetivo.year, agoraEfetivo.month, agoraEfetivo.day);
    _disparadosHoje.removeWhere(
      (chave) => !chave.startsWith(formatarDataIso(hoje)),
    );
    try {
      final medicamentos = await _medicamentoRepository.getAll();
      final registros = await _doseRepository.getByData(formatarDataIso(hoje));
      _configAtual = await _alarmeConfigRepository.carregar();
      final disparos = AlarmeCalculator.disparosDoDia(
        dia: hoje,
        medicamentos: medicamentos,
        registrosDoDia: registros,
        // Dia completo: a janela de 2 min é aplicada pela vigia abaixo.
        agora: DateTime(hoje.year, hoje.month, hoje.day),
      );
      for (final disparo in disparos) {
        if (!disparo.deveAlertar) continue;
        final horaDisparo = DateTime(
          hoje.year, hoje.month, hoje.day, disparo.horario.hour, disparo.horario.minute,
        );
        final atraso = agoraEfetivo.difference(horaDisparo);
        final venceu = !atraso.isNegative && atraso <= toleranciaAtraso;
        final chave = '${disparo.dataIso}_${disparo.horario}';
        if (venceu && !_disparadosHoje.contains(chave)) {
          _disparadosHoje.add(chave);
          _disparoAtivo = disparo;
          notifyListeners();
          return;
        }
      }
    } catch (_) {
      // Falha de leitura não interrompe a vigia; próximaExecute tenta de novo.
    }
  }

  /// Ação "Tomei" na tela de alarme: registra todo o grupo (com o padrão anti
  /// dose dupla do repositório) e encerra o disparo + cadeia OS.
  Future<void> tomada() async {
    final disparo = _disparoAtivo;
    if (disparo == null) return;
    await _scheduler.reagendarDia(_diaDo(disparo.dataIso));
    for (final item in disparo.itens) {
      if (_deveRegistrar(item)) {
        await _doseRepository.registrarStatusDose(
          medicamento: item.medicamento,
          dataIso: disparo.dataIso,
          horario: disparo.horario,
          novoStatus: StatusDose.tomada,
        );
      }
    }
    _encerrarDisparo();
  }

  /// Ação "Adiar 15 min" na tela de alarme: reagenda in-app + cadeia OS.
  Future<void> adiado({DateTime? agora}) async {
    final disparo = _disparoAtivo;
    if (disparo == null) return;
    final novo = (agora ?? DateTime.now()).add(const Duration(minutes: 15));
    await _scheduler.reagendarAdiamento(disparo.dataIso, disparo.horario, novo);
    _encerrarDisparo();
  }

  /// Usuário fechou a tela ou dose foi tratada por outra via.
  void encerrarDisparo() {
    _encerrarDisparo();
  }

  void _encerrarDisparo() {
    _disparoAtivo = null;
    notifyListeners();
  }

  bool _deveRegistrar(ItemDoseDia item) => !item.isTomada && !item.isPulada;
}

DateTime _diaDo(String dataIso) => DateTime(
      int.parse(dataIso.substring(0, 4)),
      int.parse(dataIso.substring(5, 7)),
      int.parse(dataIso.substring(8, 10)),
    );
