import 'package:material_ui/material_ui.dart';

import 'core/layout/main_layout.dart';
import 'core/services/alarme_inapp_service.dart';
import 'core/services/alarme_scheduler.dart';
import 'core/services/notification_service.dart';
import 'core/services/notificacao_acoes_router.dart';
import 'core/theme/app_theme.dart';
import 'features/alarme/views/alarme_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Alarme de medicamentos (feature 003): inicializa o canal e as vigias.
  final NotificationService notificacoes = NotificationService.instance;
  await notificacoes.init();
  // Permissões (FR-011): pedida no boot; negação degrada para inexact (R8).
  await notificacoes.garantirPermissoes();

  final NotificacaoAcoesRouter roteador = NotificacaoAcoesRouter();
  NotificationService.plugin.aoResponder = roteador.executarResposta;
  // Interações com a notificação com o app encerrado (isolate de fundo).
  NotificacaoAcoesNoBackground.handler = roteador.executarAcao;

  // Reagenda os alarmes de hoje (medicamentos novos, reload, boot).
  await AlarmeScheduler.instance.reagendarHoje();
  AlarmeInappService.instance.iniciar();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeModeController.mode,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'MedLog',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          navigatorKey: alarmeNavKey,
          home: _AlarmeNavegador(child: MainLayout()),
        );
      },
    );
  }
}

/// Chave do navigator raiz, usada para abrir/fechar a tela do alarme.
final GlobalKey<NavigatorState> alarmeNavKey = GlobalKey<NavigatorState>();

/// Observa a vigia in-app e abre a tela cheia do alarme (FR-015).
class _AlarmeNavegador extends StatefulWidget {
  const _AlarmeNavegador({required this.child});

  final Widget child;

  @override
  State<_AlarmeNavegador> createState() => _AlarmeNavegadorState();
}

class _AlarmeNavegadorState extends State<_AlarmeNavegador> {
  bool _alarmeAberto = false;

  @override
  void initState() {
    super.initState();
    AlarmeInappService.instance.addListener(_aoMudarVigia);
  }

  @override
  void dispose() {
    AlarmeInappService.instance.removeListener(_aoMudarVigia);
    super.dispose();
  }

  void _aoMudarVigia() {
    final navigator = alarmeNavKey.currentState;
    if (navigator == null) return;
    final ativo = AlarmeInappService.instance.disparoAtivo;
    if (ativo != null && !_alarmeAberto) {
      _alarmeAberto = true;
      navigator.push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => const AlarmePage(),
        ),
      );
    } else if (ativo == null) {
      _alarmeAberto = false; // AlarmePage se fecha sozinha com tomada/adiar.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
