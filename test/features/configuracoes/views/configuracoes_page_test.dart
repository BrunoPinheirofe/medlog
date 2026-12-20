import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository.dart';
import 'package:medlog/features/configuracoes/views/configuracoes_page.dart';

class _FakeAlarmeConfigRepository implements AlarmeConfigRepository {
  AlarmeConfig config = const AlarmeConfig();

  @override
  Future<AlarmeConfig> carregar() async => config;

  @override
  Future<void> salvar(AlarmeConfig novaConfig) async {
    config = novaConfig;
  }
}

void main() {
  testWidgets('Exibe aviso de privacidade offline e persiste toggle de alertas críticos', (tester) async {
    final repo = _FakeAlarmeConfigRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: ConfiguracoesPage(repositorio: repo),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card_privacidade_offline')), findsOneWidget);
    expect(find.textContaining('100% offline'), findsOneWidget);
    expect(repo.config.alertasCriticos, isFalse);

    await tester.tap(find.byKey(const Key('switch_alertas_criticos')));
    await tester.pumpAndSettle();

    expect(repo.config.alertasCriticos, isTrue);
    expect(find.textContaining('Não Perturbe'), findsWidgets);
  });

  testWidgets('Inicia com switch ligado quando alertasCriticos já é true e permite desativar', (tester) async {
    final repo = _FakeAlarmeConfigRepository()
      ..config = const AlarmeConfig(alertasCriticos: true);

    await tester.pumpWidget(
      MaterialApp(
        home: ConfiguracoesPage(repositorio: repo),
      ),
    );
    await tester.pumpAndSettle();

    final switchWidget = tester.widget<SwitchListTile>(
      find.byKey(const Key('switch_alertas_criticos')),
    );
    expect(switchWidget.value, isTrue);

    await tester.tap(find.byKey(const Key('switch_alertas_criticos')));
    await tester.pumpAndSettle();

    expect(repo.config.alertasCriticos, isFalse);
  });
}
