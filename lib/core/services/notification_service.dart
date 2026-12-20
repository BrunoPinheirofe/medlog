import 'dart:async';
import 'dart:convert';
import "dart:typed_data";
import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/alarme/domain/alarme_calculator.dart';
import '../../features/alarme/models/alarme_config.dart';
import '../../features/medicamentos/domain/schedule_calculator.dart';
import 'notificacao_acoes_router.dart';

/// Ação selecionada em uma notificação de alarme (FR-003).
enum AcoesAlarme { tomei, adiar, pular }

/// Payload codificado dentro da notificação; permite reabrir a dose do grupo
/// após interação (inclusive em outro isolate).
class AlarmePayload {
  final String dataIso;
  final String horario; // HH:mm
  final List<String> medicamentoIds;

  const AlarmePayload({
    required this.dataIso,
    required this.horario,
    required this.medicamentoIds,
  });

  factory AlarmePayload.fromDisparo(DisparoAlarme disparo) => AlarmePayload(
        dataIso: disparo.dataIso,
        horario: ScheduleCalculator.formatar(disparo.horario),
        medicamentoIds: [
          for (final item in disparo.itens) item.medicamento.id,
        ],
      );

  factory AlarmePayload.fromJson(String json) {
    final map = (jsonDecode(json) as Map).cast<String, Object?>();
    return AlarmePayload(
      dataIso: map['data']! as String,
      horario: map['horario']! as String,
      medicamentoIds: [
        for (final id in (map['medicamentoIds'] as List? ?? [])) id! as String,
      ],
    );
  }

  String toJson() => jsonEncode({
        'data': dataIso,
        'horario': horario,
        'medicamentoIds': medicamentoIds,
      });
}

/// Quantidade máxima de rodadas de re-toque pré-agendadas no background (R3).
const int rodadasBackgroundTotal = 12;

/// Id de uma rodada dentro da cadeia: baseId*100 + índice (0..12).
int idDaRodada(int baseId, int indice) => baseId * 100 + indice;

/// Descrição de um agendamento de alarme a ser realizado pelo canal.
class AlarmeAgendamento {
  final int id;
  final String titulo;
  final String corpo;
  final DateTime disparo;
  final String payload;
  final bool comSom;
  final String som;

  /// Controle de vibração para este agendamento.
  final bool vibracaoHabilitada;

  /// Quando `true`, usa canal Android com `bypassDnd: true`.
  final bool alertasCriticos;

  /// Minutos de adiamento exibidos na ação da notificação Android.
  final int minutosAdiamento;

  /// Som toca por até 60 s e a notificação se cancela sozinha (FR-014).
  final int timeoutSegundos;

  final bool comAcoes;

  const AlarmeAgendamento({
    required this.id,
    required this.titulo,
    required this.corpo,
    required this.disparo,
    required this.payload,
    required this.comSom,
    required this.som,
    this.timeoutSegundos = 60,
    this.comAcoes = true,
    this.vibracaoHabilitada = true,
    this.alertasCriticos = false,
    this.minutosAdiamento = 15,
  });
}

/// Abstração do transporte de notificações — implementada pelo plugin real
/// e por fake nos testes (contracts/alarme-contract.md §2).
abstract class AlarmeCanal {
  Future<void> inicializar();
  Future<void> agendar(AlarmeAgendamento agendamento);
  Future<void> cancelar(int id);
  Future<bool> garantirPermissoes();
}

/// Conversão de um DateTime local em TZDateTime absoluta (em UTC), evitando
/// dependência de nomes de fuso do dispositivo.
tz.TZDateTime tzDaHoraLocal(DateTime local) {
  return tz.TZDateTime.from(local, tz.UTC);
}

/// Canal real sobre `flutter_local_notifications`.
class NotificacoesPluginCanal implements AlarmeCanal {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const String canalId = 'alarme_doses';
  static const String canalNome = 'Alarmes de medicamento';
  static const String canalDescricao =
      'Alarme audível no horário de cada dose do dia.';

  /// Callback do isolate principal (aplicação ativa).
  Future<void> Function(NotificationResponse response)? aoResponder;

  bool _alarmeExatoPermitido = true;

  static String _somNormalizado(String som) =>
      sonsAlarmeDisponiveis.contains(som) ? som : somAlarmePadrao;

  /// Identificador do canal Android vinculado a cada som ou ao modo silencioso
  /// (Android 8+ trava som, `playSound` e `bypassDnd` após a criação do canal).
  static String canalIdPara({
    required bool comSom,
    required String som,
    bool alertasCriticos = false,
  }) {
    final base = comSom
        ? '${canalId}_${_somNormalizado(som)}'
        : '${canalId}_silencioso';
    return alertasCriticos ? '${base}_critico' : base;
  }

  @override
  Future<void> inicializar() async {
    tzdata.initializeTimeZones();

    final android = const AndroidInitializationSettings('@mipmap/ic_launcher');
    final ios = const DarwinInitializationSettings(
      requestAlertPermission: false, // pedidos explícitos em garantirPermissoes
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) => aoResponder?.call(response),
      onDidReceiveBackgroundNotificationResponse: alarmaNotificacaoBackgroundHandler,
    );

    // Canais dedicados por som + silencioso (e variantes críticas com bypassDnd).
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      for (final critico in [false, true]) {
        final sufixo = critico ? ' • crítico' : '';
        for (final som in sonsAlarmeDisponiveis) {
          await androidPlugin.createNotificationChannel(
            AndroidNotificationChannel(
              canalIdPara(comSom: true, som: som, alertasCriticos: critico),
              '$canalNome ($som$sufixo)',
              description: canalDescricao,
              importance: Importance.max,
              playSound: true,
              bypassDnd: critico,
              sound: RawResourceAndroidNotificationSound(som),
              audioAttributesUsage: AudioAttributesUsage.alarm,
            ),
          );
        }
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            canalIdPara(
              comSom: false,
              som: somAlarmePadrao,
              alertasCriticos: critico,
            ),
            '$canalNome (silencioso$sufixo)',
            description: canalDescricao,
            importance: Importance.max,
            playSound: false,
            bypassDnd: critico,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );
      }
    }
  }

  @override
  Future<void> agendar(AlarmeAgendamento a) async {
    final somValido = _somNormalizado(a.som);
    final canalIdAlvo = canalIdPara(
      comSom: a.comSom,
      som: somValido,
      alertasCriticos: a.alertasCriticos,
    );
    final androidVibrationPattern =
        a.vibracaoHabilitada ? Int64List.fromList([0, 500, 200, 500]) : null;
    final android = AndroidNotificationDetails(
      canalIdAlvo,
      canalNome,
      channelDescription: canalDescricao,
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      playSound: a.comSom,
      sound: a.comSom ? RawResourceAndroidNotificationSound(somValido) : null,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      vibrationPattern: androidVibrationPattern,
      timeoutAfter: a.timeoutSegundos * 1000,
      actions: a.comAcoes
          ? [
              const AndroidNotificationAction(
                'tomei',
                'Tomei',
                showsUserInterface: false,
                cancelNotification: true,
              ),
              AndroidNotificationAction(
                'adiar',
                'Adiar ${a.minutosAdiamento} min',
                showsUserInterface: false,
                cancelNotification: true,
              ),
              const AndroidNotificationAction(
                'pular',
                'Pular',
                showsUserInterface: false,
                cancelNotification: true,
              ),
            ]
          : null,
    );
    final ios = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: a.comSom,
      presentBanner: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );
    final detalhes = NotificationDetails(android: android, iOS: ios);
    final dataAgendada = tzDaHoraLocal(a.disparo);
    final modo = _alarmeExatoPermitido
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    try {
      await _plugin.zonedSchedule(
        id: a.id,
        title: a.titulo,
        body: a.corpo,
        scheduledDate: dataAgendada,
        notificationDetails: detalhes,
        androidScheduleMode: modo,
        payload: a.payload,
      );
    } catch (_) {
      if (modo == AndroidScheduleMode.exactAllowWhileIdle) {
        await _plugin.zonedSchedule(
          id: a.id,
          title: a.titulo,
          body: a.corpo,
          scheduledDate: dataAgendada,
          notificationDetails: detalhes,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: a.payload,
        );
      } else {
        rethrow;
      }
    }
  }

  @override
  Future<void> cancelar(int id) => _plugin.cancel(id: id);

  @override
  Future<bool> garantirPermissoes() async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;

    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final notifOk = await android?.requestNotificationsPermission() ?? true;
      final exatoOk = await android?.requestExactAlarmsPermission() ?? true;
      _alarmeExatoPermitido = exatoOk;
      return notifOk && exatoOk;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true, badge: true) ?? true;
  }
}

/// Coordena o agendamento de alarmes de dose (contracts/alarme-contract.md §2).
class NotificationService {
  NotificationService({AlarmeCanal? canal})
      : _canal = canal ?? plugin;

  /// Canal real compartilhado; main.dart usa `aoResponder` dele.
  static final NotificacoesPluginCanal plugin = NotificacoesPluginCanal();

  static final NotificationService instance = NotificationService();

  final AlarmeCanal _canal;
  bool _inicializado = false;

  /// Trata 12 rodadas de re-toque background a +5 min (research R3).
  static const int rodadasBackground = rodadasBackgroundTotal;

  Future<void> init() async {
    if (_inicializado) return;
    await _canal.inicializar();
    _inicializado = true;
  }

  /// Pediu permissões runtime (Android 33+ POST_NOTIFICATIONS, alarme exato).
  Future<bool> garantirPermissoes() => _canal.garantirPermissoes();

  /// Re-agenda o dia inteiro: cancela as cadeias de todos os grupos e agenda
  /// novamente apenas os grupos com `deveAlertar` (FR-002).
  Future<void> reagendarDia({
    required DateTime dia,
    required List<DisparoAlarme> disparos,
    required bool comSom,
    required String som,
    required bool vibracaoHabilitada,
    bool alertasCriticos = false,
    int minutosAdiamento = 15,
  }) async {
    for (final disparo in disparos) {
      await cancelarCadeia(dataIso: disparo.dataIso, horario: disparo.horario);
    }

    final titulo = 'Hora do seu medicamento';
    for (final disparo in disparos) {
      if (!disparo.deveAlertar) continue;
      await _agendarCadeia(
        disparo: disparo,
        disparoInicial: DateTime(
          dia.year, dia.month, dia.day, disparo.horario.hour, disparo.horario.minute,
        ),
        titulo: titulo,
        comSom: comSom,
        som: som,
        vibracaoHabilitada: vibracaoHabilitada,
        alertasCriticos: alertasCriticos,
        minutosAdiamento: minutosAdiamento,
      );
    }
  }

  /// "Adiar X min" (FR-003): cancela a cadeia atual e rearranja a mesma dose
  /// a partir de [novoDisparo], com a cadeia recomeçada (repetível).
  Future<void> reagendarPosAdiamento({
    required DisparoAlarme disparo,
    required DateTime novoDisparo,
    required bool comSom,
    required String som,
    required bool vibracaoHabilitada,
    bool alertasCriticos = false,
    int minutosAdiamento = 15,
  }) async {
    await cancelarCadeia(dataIso: disparo.dataIso, horario: disparo.horario);
    await _agendarCadeia(
      disparo: disparo,
      disparoInicial: novoDisparo,
      titulo: 'Hora do seu medicamento',
      comSom: comSom,
      som: som,
      vibracaoHabilitada: vibracaoHabilitada,
      alertasCriticos: alertasCriticos,
      minutosAdiamento: minutosAdiamento,
    );
  }

  /// Cancela uma rodada de notificação específica (para o som na hora).
  Future<void> cancelarNotificacao(int id) => _canal.cancelar(id);

  /// Cancela todas as rodadas pendentes do grupo (FR-004/FR-010).
  Future<void> cancelarCadeia({
    required String dataIso,
    required TimeOfDay horario,
  }) async {
    final base = AlarmeAgendamentoPlaceholder(
      dataIso: dataIso,
      horario: horario,
    ).baseId;
    for (var i = 0; i <= rodadasBackground; i++) {
      await _canal.cancelar(idDaRodada(base, i));
    }
  }

  Future<void> _agendarCadeia({
    required DisparoAlarme disparo,
    required DateTime disparoInicial,
    required String titulo,
    required bool comSom,
    required String som,
    required bool vibracaoHabilitada,
    bool alertasCriticos = false,
    int minutosAdiamento = 15,
  }) async {
    final payload = AlarmePayload.fromDisparo(disparo).toJson();
    final rodadas = [
      disparoInicial,
      ...AlarmeCalculator.proximosReToques(disparo: disparoInicial),
    ];

    for (var i = 0; i < rodadas.length; i++) {
      final disparoRodada = rodadas[i];
      if (disparoRodada.isBefore(DateTime.now())) continue; // nunca no passado
      await _canal.agendar(AlarmeAgendamento(
        id: idDaRodada(disparo.baseId, i),
        titulo: titulo,
        corpo: disparo.mensagemCerta,
        disparo: disparoRodada,
        payload: payload,
        comSom: comSom,
        som: som,
        vibracaoHabilitada: vibracaoHabilitada,
        alertasCriticos: alertasCriticos,
        minutosAdiamento: minutosAdiamento,
      ));
    }
  }
}

/// Helper interno para derivar [DisparoAlarme.baseId] a partir do par (data, horário)
/// sem materializar objetos.
class AlarmeAgendamentoPlaceholder {
  final String dataIso;
  final TimeOfDay horario;

  const AlarmeAgendamentoPlaceholder({
    required this.dataIso,
    required this.horario,
  });

  int get baseId => DisparoAlarme.calcularBaseId(dataIso, horario);
}

/// Converte uma notificação clicada em um par (ação, payload) para roteamento
/// (contracts/alarme-contract.md §6 / usado por NotificacaoAcoesRouter).
({AcoesAlarme? acao, AlarmePayload? payload, String? acaoBruta, int? notificacaoId})
decodificarRespostaNotificacao({required String? payload, required String? actionId}) {
  return (
    acao: switch (actionId) {
      'tomei' => AcoesAlarme.tomei,
      'adiar' => AcoesAlarme.adiar,
      'pular' => AcoesAlarme.pular,
      _ => null,
    },
    payload: payload == null ? null : AlarmePayload.fromJson(payload),
    acaoBruta: actionId,
    notificacaoId: null,
  );
}

/// Handler de background isolate — deve ser função de nível superior para que
/// o plugin a invoque sem a UI (ação escolhida na notificação com app fechado).
/// Em isolate próprio, inicializa o binding e executa via [NotificacaoAcoesRouter].
@pragma('vm:entry-point')
Future<void> alarmaNotificacaoBackgroundHandler(NotificationResponse response) async {
  final decod = decodificarRespostaNotificacao(
    payload: response.payload,
    actionId: response.actionId,
  );
  final acao = decod.acao;
  if (acao == null || decod.payload == null) return;

  if (NotificacaoAcoesNoBackground.handler != null) {
    await NotificacaoAcoesNoBackground.executar(acao: acao, payload: decod.payload!);
    return;
  }

  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  await NotificacaoAcoesRouter().executarResposta(response);
}

/// Execução das ações da notificação sem a UI da aplicação (isolate de fundo).
/// main.dart injeta o roteador real (com repositórios) nesta variável estática.
class NotificacaoAcoesNoBackground {
  static Future<void> Function(AcoesAlarme acao, AlarmePayload payload)? handler;

  static Future<void> executar({
    required AcoesAlarme acao,
    required AlarmePayload payload,
  }) async {
    final tratador = handler;
    if (tratador != null) {
      await tratador(acao, payload);
    }
  }
}