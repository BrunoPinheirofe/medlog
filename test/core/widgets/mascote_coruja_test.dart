import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/widgets/mascote_coruja.dart';

void main() {
  tearDown(() {
    MascoteController.habilitado.value = true;
  });

  testWidgets('renderiza sprite idle e troca para happy ao tocar',
      (tester) async {
    var toques = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MascoteCoruja(
              animar: false,
              onTap: () => toques++,
            ),
          ),
        ),
      ),
    );

    final imageInicial = tester.widget<Image>(find.byType(Image));
    expect((imageInicial.image as AssetImage).assetName, MascoteAssets.idle);

    await tester.tap(find.byType(MascoteCoruja));
    await tester.pump();

    expect(toques, 1);
    final imageFeliz = tester.widget<Image>(find.byType(Image));
    expect((imageFeliz.image as AssetImage).assetName, MascoteAssets.happy);

    // Avança além do timer de retorno ao idle.
    await tester.pump(const Duration(milliseconds: 1500));
    final imageApos = tester.widget<Image>(find.byType(Image));
    expect((imageApos.image as AssetImage).assetName, MascoteAssets.idle);
  });

  testWidgets('respeita MediaQuery.disableAnimations sem agendar piscada',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: MascoteCoruja(animar: true),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 4));
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, MascoteAssets.idle);
  });

  testWidgets('MascoteEspiandoOverlay respeita controller e visibilidade',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              MascoteEspiandoOverlay(visivel: true),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('mascote_espiando')), findsOneWidget);

    MascoteController.habilitado.value = false;
    await tester.pump();
    expect(find.byKey(const Key('mascote_espiando')), findsNothing);

    MascoteController.habilitado.value = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              MascoteEspiandoOverlay(visivel: false),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('mascote_espiando')), findsNothing);
  });
}
