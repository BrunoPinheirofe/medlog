import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/medicamentos/bloc/cadastro_medicamento_bloc.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';
import 'package:medlog/features/medicamentos/services/medicamento_foto_service.dart';
import 'package:medlog/features/medicamentos/views/detalhe_medicamento_page.dart';
import 'package:medlog/features/medicamentos/views/etapas/etapa_estoque_instrucoes.dart';

import '../repositories/fake_repository.dart';

/// PNG transparente 1x1 válido para que Image.file decodifique sem erro nos testes.
final Uint8List _png1x1 = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class _FakeFotoService extends MedicamentoFotoService {
  _FakeFotoService(this.caminhosPorTipo);

  final Map<String, String> caminhosPorTipo;

  @override
  Future<String?> selecionarESalvar({
    required ImageSource source,
    required String tipo,
  }) async {
    return caminhosPorTipo[tipo];
  }

  @override
  Future<void> removerArquivo(String? caminho) async {}
}

void main() {
  late Directory tempDir;
  late String fotoCaixaPath;
  late String fotoCompPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('medlog_fotos_widget_');
    fotoCaixaPath = '${tempDir.path}/caixa.png';
    fotoCompPath = '${tempDir.path}/comprimido.png';
    File(fotoCaixaPath).writeAsBytesSync(_png1x1);
    File(fotoCompPath).writeAsBytesSync(_png1x1);
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('EtapaEstoqueInstrucoes — fotos (0, 1, 2 e remoção)', () {
    testWidgets('exibe 0 fotos, adiciona caixa (1), adiciona comprimido (2) e remove ambas', (tester) async {
      final repo = FakeMedicamentoRepository();
      final fotoService = _FakeFotoService({
        'caixa': fotoCaixaPath,
        'comprimido': fotoCompPath,
      });
      final bloc = CadastroMedicamentoBloc(
        repository: repo,
        fotoService: fotoService,
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: bloc,
              child: EtapaEstoqueInstrucoes(fotoService: fotoService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rola até a seção de fotos.
      await tester.scrollUntilVisible(
        find.byKey(const Key('btn_foto_caixa')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // 0 fotos: nenhum botão Remover.
      expect(find.text('Toque para adicionar'), findsNWidgets(2));
      expect(find.text('Remover'), findsNothing);

      // Adiciona foto da caixa (1 foto).
      await tester.tap(find.byKey(const Key('btn_foto_caixa')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escolher da galeria'));
      await tester.pumpAndSettle();

      expect(bloc.state.fotoUrl, fotoCaixaPath);
      expect(find.text('Remover'), findsOneWidget);
      expect(find.text('Toque para adicionar'), findsOneWidget);

      // Adiciona foto do comprimido (2 fotos).
      await tester.tap(find.byKey(const Key('btn_foto_comprimido')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tirar foto'));
      await tester.pumpAndSettle();

      expect(bloc.state.fotoComprimidoUrl, fotoCompPath);
      expect(find.text('Remover'), findsNWidgets(2));
      expect(find.text('Toque para adicionar'), findsNothing);

      // Remove a primeira foto (caixa).
      await tester.tap(find.text('Remover').first);
      await tester.pumpAndSettle();
      expect(bloc.state.fotoUrl, isNull);
      expect(find.text('Remover'), findsOneWidget);

      // Remove a segunda foto (comprimido).
      await tester.tap(find.text('Remover').first);
      await tester.pumpAndSettle();
      expect(bloc.state.fotoComprimidoUrl, isNull);
      expect(find.text('Remover'), findsNothing);
    });
  });

  group('DetalheMedicamentoPage — fotos (0, 1 e 2)', () {
    testWidgets('oculta seção quando há 0 fotos', (tester) async {
      const med = Medicamento(
        id: 'm0',
        nome: 'Dipirona',
        forma: FormaMedicamento.comprimido,
        frequencia: Frequencia.umaVez,
        horarios: [TimeOfDay(hour: 8, minute: 0)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetalheMedicamentoPage(
            medicamento: med,
            repository: FakeMedicamentoRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fotos do Medicamento'), findsNothing);
    });

    testWidgets('exibe apenas Caixa quando há 1 foto', (tester) async {
      final med = Medicamento(
        id: 'm1',
        nome: 'Dipirona',
        forma: FormaMedicamento.capsula,
        frequencia: Frequencia.umaVez,
        horarios: const [TimeOfDay(hour: 8, minute: 0)],
        fotoUrl: fotoCaixaPath,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetalheMedicamentoPage(
            medicamento: med,
            repository: FakeMedicamentoRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fotos do Medicamento'), findsOneWidget);
      expect(find.text('Caixa'), findsOneWidget);
      expect(find.text('Comprimido'), findsNothing);
    });

    testWidgets('exibe Caixa e Comprimido quando há 2 fotos', (tester) async {
      final med = Medicamento(
        id: 'm2',
        nome: 'Dipirona',
        forma: FormaMedicamento.capsula,
        frequencia: Frequencia.umaVez,
        horarios: const [TimeOfDay(hour: 8, minute: 0)],
        fotoUrl: fotoCaixaPath,
        fotoComprimidoUrl: fotoCompPath,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetalheMedicamentoPage(
            medicamento: med,
            repository: FakeMedicamentoRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fotos do Medicamento'), findsOneWidget);
      expect(find.text('Caixa'), findsOneWidget);
      expect(find.text('Comprimido'), findsOneWidget);
    });
  });
}
