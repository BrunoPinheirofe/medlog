import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/theme/app_theme.dart';
import 'package:medlog/features/checkin/checkin_page.dart';
import 'package:medlog/features/checkin/models/checkin.dart';
import 'package:medlog/features/checkin/models/efeito_colateral.dart';
import 'package:medlog/features/checkin/repositories/checkin_repository.dart';

class FakeCheckinRepo implements CheckinRepository {
  final Map<String, Checkin> storage = {};
  Checkin? ultimoSalvo;

  @override
  Future<Checkin?> getByData(String dataIso) async => storage[dataIso];

  @override
  Future<List<Checkin>> getPeriodo(String dataInicioIso, String dataFimIso) async =>
      storage.values.toList();

  @override
  Future<void> save(Checkin checkin) async {
    storage[checkin.data] = checkin;
    ultimoSalvo = checkin;
  }

  @override
  Future<void> delete(String id) async {
    storage.removeWhere((_, c) => c.id == id);
  }
}

void main() {
  Widget criarApp(CheckinRepository repo, {DateTime? dataInicial}) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: CheckinPage(
          repository: repo,
          dataInicial: dataInicial ?? DateTime(2026, 11, 3),
        ),
      ),
    );
  }

  testWidgets('Renderiza as 5 métricas, efeitos colaterais e botão salvar', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeCheckinRepo();
    await tester.pumpWidget(criarApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Como você está se sentindo?'), findsOneWidget);
    expect(find.text('Humor'), findsOneWidget);
    expect(find.text('Ansiedade'), findsOneWidget);
    expect(find.text('Foco'), findsOneWidget);
    expect(find.text('Energia'), findsOneWidget);
    expect(find.text('Qualidade do Sono'), findsOneWidget);
    expect(find.text('Efeitos Colaterais'), findsOneWidget);
    expect(find.byKey(const Key('btn_salvar_checkin')), findsOneWidget);
  });

  testWidgets('Tocar nas métricas e salvar persiste no repositório com SnackBar', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeCheckinRepo();
    await tester.pumpWidget(criarApp(repo));
    await tester.pumpAndSettle();

    // Seleciona Humor 5 (Ótimo) e Energia 4 (Disposto)
    await tester.tap(find.byKey(const Key('btn_humor_5')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_energia_4')));
    await tester.pumpAndSettle();

    // Seleciona efeito colateral Náusea
    await tester.tap(find.byKey(const Key('chip_efeito_Náusea')));
    await tester.pumpAndSettle();

    // Altera intensidade para Médio
    await tester.tap(find.byKey(const Key('btn_intensidade_Náusea_medio')));
    await tester.pumpAndSettle();

    // Insere anotação
    await tester.enterText(find.byKey(const Key('input_notas_checkin')), 'Dia tranquilo');
    await tester.pumpAndSettle();

    // Clica em Salvar
    await tester.tap(find.byKey(const Key('btn_salvar_checkin')));
    await tester.pumpAndSettle();

    expect(find.text('Check-in salvo com sucesso!'), findsOneWidget);
    expect(repo.ultimoSalvo, isNotNull);
    expect(repo.ultimoSalvo!.humor, 5);
    expect(repo.ultimoSalvo!.energia, 4);
    expect(repo.ultimoSalvo!.notas, 'Dia tranquilo');
    expect(repo.ultimoSalvo!.efeitosColaterais, hasLength(1));
    expect(repo.ultimoSalvo!.efeitosColaterais.first.nome, 'Náusea');
    expect(
      repo.ultimoSalvo!.efeitosColaterais.first.intensidade,
      IntensidadeEfeitoColateral.medio,
    );
  });

  testWidgets('Navegar entre datas atualiza o check-in carregado', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeCheckinRepo();
    repo.storage['2026-11-02'] = Checkin(
      id: 'chk-ontem',
      data: '2026-11-02',
      humor: 2,
      criadoEm: 1000,
      atualizadoEm: 1000,
    );

    await tester.pumpWidget(criarApp(repo, dataInicial: DateTime(2026, 11, 3)));
    await tester.pumpAndSettle();

    // Volta para o dia anterior
    await tester.tap(find.byKey(const Key('btn_data_anterior')));
    await tester.pumpAndSettle();

    // Ontem tinha humor 2 (Mal)
    expect(find.text('(Mal)'), findsOneWidget);

    // Avança para hoje
    await tester.tap(find.byKey(const Key('btn_data_proxima')));
    await tester.pumpAndSettle();

    // Hoje não tem humor preenchido ainda
    expect(find.text('(Mal)'), findsNothing);
  });
}
