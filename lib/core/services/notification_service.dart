import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/alarme/domain/alarme_calculator.dart';
import '../../features/medicamentos/domain/schedule_calculator.dart';

/// Ação selecionada em uma notificação de alarme (FR-003).
enum AcoesAlarme { tomei, adiar }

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

    // Canal de alarme: uso alarm e som padrão do res/raw embutido.
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            canalId,
            canalNome,
            description: canalDescricao,
            importance: Importance.max,
            playSound: true,
            sound: const RawResourceAndroidNotificationSound('padrao'),
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );
  }

  @override
  Future<void> agendar(AlarmeAgendamento a) async {
    final somAsset = a.comSom ? a.som : null;
    final android = AndroidNotificationDetails(
      canalId,
      canalNome,
      channelDescription: canalDescricao,
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      playSound: a.comSom,
      sound: somAsset == null
          ? null
          : RawResourceAndroidNotificationSound('$somAsset.wav'),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      timeoutAfter: a.timeoutSegundos,
      actions: a.comAcoes
          ? [
              const AndroidNotificationAction('tomei', 'Tomei'),
              const AndroidNotificationAction('adiar', 'Adiar 15 min'),
            ]
          : null,
    );
    final ios = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: a.comSom,
      presentBanner: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );
    await _plugin.zonedSchedule(
      id: a.id,
      title: a.titulo,
      body: a.corpo,
      scheduledDate: tzDaHoraLocal(a.disparo),
      notificationDetails: NotificationDetails(android: android, iOS: ios),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: a.payload,
    );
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
      );
    }
  }

  /// "Adiar 15 min" (FR-003): cancela a cadeia atual e rearranja a mesma dose
  /// a partir de [novoDisparo], com a cadeia recomeçada (repetível).
  Future<void> reagendarPosAdiamento({
    required DisparoAlarme disparo,
    required DateTime novoDisparo,
    required bool comSom,
    required String som,
  }) async {
    await cancelarCadeia(dataIso: disparo.dataIso, horario: disparo.horario);
    await _agendarCadeia(
      disparo: disparo,
      disparoInicial: novoDisparo,
      titulo: 'Hora do seu medicamento',
      comSom: comSom,
      som: som,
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

  int get baseId {
    final d = dataIso.replaceAll('-', '');
    final mm = horario.hour * 100 + horario.minute;
    return int.parse('$d$mm');
  }
}

/// Converte uma notificação clicada em um par (ação, payload) para roteamento
/// (contracts/alarme-contract.md §6 / usado por NotificacaoAcoesRouter).
({AcoesAlarme? acao, AlarmePayload? payload, String? acaoBruta, int? notificacaoId})
decodificarRespostaNotificacao({required String? payload, required String? actionId}) {
  return (
    acao: switch (actionId) {
      'tomei' => AcoesAlarme.tomei,
      'adiar' => AcoesAlarme.adiar,
      _ => null,
    },
    payload: payload == null ? null : AlarmePayload.fromJson(payload),
    acaoBruta: actionId,
    notificacaoId: null,
  );
}

/// Handler de background isolate — deve ser função de nível superior para que
/// o plugin a invoque sem a UI (ação escolhida na notificação com app fechado).
/// A lógica concreta são repos e `AlarmeConfigRepository` injetados em main.dart.
@pragma('vm:entry-point')
Future<void> alarmaNotificacaoBackgroundHandler(NotificationResponse response) async {
  final decod = decodificarRespostaNotificacao(
    payload: response.payload,
    actionId: response.actionId,
  );
  final acao = decod.acao;
  if (acao == null || decod.payload == null) return;

  await NotificacaoAcoesNoBackground.executar(acao: acao, payload: decod.payload!);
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