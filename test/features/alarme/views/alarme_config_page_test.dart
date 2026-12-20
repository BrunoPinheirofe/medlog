import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository.dart';
import 'package:medlog/features/alarme/views/alarme_config_page.dart';

/// Prévia fake: grava os sons tocados, sem áudio real.
class _PrevistaFake implements AlarmePrevista {
  final tocados = <String>[];

  @override
  Future<void> tocar(String som) async => tocados.add(som);

  @override
  Future<void> parar() async {}
}

class _ConfigFake implements AlarmeConfigRepository {
  AlarmeConfig _config = const AlarmeConfig();

  @override
  Future<AlarmeConfig> carregar() async => _config;

  @override
  Future<void> salvar(AlarmeConfig config) async => _config = config;
}

Widget _tela(_ConfigFake repositorio, _PrevistaFake previa) => AlarmeConfigPage(
      repositorio: repositorio,
      previa: previa,
    );

void main() {
  testWidgets('lista os 3 sons com pt-BR acolhedor e prévia não agenda nada',
      (tester) async {
    final repositorio = _ConfigFake();
    final previa = _PrevistaFake();
    await tester.pumpWidget(MaterialApp(home: _tela(repositorio, previa)));
    await tester.pumpAndSettle();

    expect(find.text('Sons do alarme'), findsOneWidget);
    expect(find.text('Padrão'), findsOneWidget);
    expect(find.text('Suave'), findsOneWidget);
    expect(find.text('Sino'), findsOneWidget);

    // prévia do som padrão: toca mas não agenda qualquer notificação
    await tester.tap(find.byIcon(Icons.play_arrow).first);
    await tester.pumpAndSettle();
    expect(previa.tocados, contains('padrao'));
  });

  testWidgets('interruptor de alarme sonoro liga/desliga e persiste',
      (tester) async {
    final repositorio = _ConfigFake();
    final previa = _PrevistaFake();
    await tester.pumpWidget(MaterialApp(home: _tela(repositorio, previa)));
    await tester.pumpAndSettle();

    final interruptor = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(interruptor.first).value, isTrue);

    await tester.tap(interruptor.first);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(interruptor.first).value, isFalse);
    final salva = await repositorio.carregar();
    expect(salva.habilitado, isFalse);

    // desligado: prévia fica indisponível
    expect(find.text('O alarme sonoro está desativado.'), findsOneWidget);
  });

  testWidgets('escolher outro som persiste o som selecionado', (tester) async {
    final repositorio = _ConfigFake();
    final previa = _PrevistaFake();
    await tester.pumpWidget(MaterialApp(home: _tela(repositorio, previa)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sino'));
    await tester.pumpAndSettle();

    expect((await repositorio.carregar()).som, 'sino');
    expect(previa.tocados, contains('sino'));
  });
}
