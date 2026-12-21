import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/medicamentos/medicamentos_page.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../repositories/fake_repository.dart';

void main() {
  const dipirona = Medicamento(
    id: '1',
    nome: 'Dipirona',
    forma: FormaMedicamento.comprimido,
    doseValor: 500,
    doseUnidade: 'mg',
    frequencia: Frequencia.duasVezes,
    horarios: [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
    estoqueAtual: 2,
    estoqueMinimo: 5,
  );
  const ibuprofeno = Medicamento(
    id: '2',
    nome: 'Ibuprofeno',
    forma: FormaMedicamento.gota,
    frequencia: Frequencia.quandoNecessario,
    horarios: [],
    estoqueAtual: 30,
    estoqueMinimo: 5,
  );

  testWidgets('Exibe os medicamentos persistidos no repositório', (tester) async {
    final repository = FakeMedicamentoRepository()
      ..store[dipirona.id] = dipirona
      ..store[ibuprofeno.id] = ibuprofeno;

    await tester.pumpWidget(MaterialApp(home: MedicamentosPage(repository: repository)));
    await tester.pumpAndSettle();

    expect(find.text('Dipirona'), findsOneWidget);
    expect(find.text('Ibuprofeno'), findsOneWidget);
    // Sinaliza estoque baixo e frequência SOS
    expect(find.textContaining('Restam 2 un.'), findsOneWidget);
    expect(find.textContaining('Quando necessário (SOS)'), findsOneWidget);
  });

  testWidgets('Exibe estado vazio quando não há medicamentos', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MedicamentosPage(repository: FakeMedicamentoRepository())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Nenhum remédio cadastrado'), findsOneWidget);
    expect(find.text('Cadastrar primeiro remédio'), findsOneWidget);
  });

  testWidgets('Exclui o medicamento pela tela de detalhes após confirmação e permite desfazer no SnackBar',
      (tester) async {
    final repository = FakeMedicamentoRepository()
      ..store[dipirona.id] = dipirona
      ..store[ibuprofeno.id] = ibuprofeno;

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: MedicamentosPage(repository: repository))),
    );
    await tester.pumpAndSettle();

    // Abre a tela de detalhes da Dipirona e aciona a exclusão pelo rodapé
    await tester.tap(find.text('Dipirona'));
    await tester.pumpAndSettle();
    final btnRemover = find.byKey(const Key('btn_remover_medicamento'));
    await tester.scrollUntilVisible(btnRemover, 200);
    await tester.tap(btnRemover);
    await tester.pumpAndSettle();
    expect(find.text('Remover Dipirona?'), findsOneWidget);

    // Confirma exclusão
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();

    // Item foi removido e o SnackBar de desfazer está visível
    expect(repository.store.containsKey('1'), isFalse);
    expect(find.text('Dipirona foi removido'), findsOneWidget);
    expect(find.text('Desfazer'), findsOneWidget);

    // Clica em Desfazer no SnackBar
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();

    // O medicamento foi restaurado no repositório e na lista
    expect(repository.store.containsKey('1'), isTrue);
    expect(find.text('Dipirona'), findsOneWidget);
  });

  testWidgets('Swipe horizontal não remove medicamento acidentalmente',
      (tester) async {
    final repository = FakeMedicamentoRepository()
      ..store[dipirona.id] = dipirona
      ..store[ibuprofeno.id] = ibuprofeno;

    await tester.pumpWidget(MaterialApp(home: MedicamentosPage(repository: repository)));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Dipirona'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Remover Dipirona?'), findsNothing);
    expect(repository.store.containsKey('1'), isTrue);
  });

  testWidgets('Abre página de detalhes ao tocar no medicamento e permite editar',
      (tester) async {
    final repository = FakeMedicamentoRepository()
      ..store[dipirona.id] = dipirona;

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: MedicamentosPage(repository: repository))),
    );
    await tester.pumpAndSettle();

    // Toca no card da Dipirona para abrir detalhes
    await tester.tap(find.text('Dipirona'));
    await tester.pumpAndSettle();

    expect(find.text('Detalhes do medicamento'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(
      find.text('Atenção: Restam apenas 2 comprimidos. Hora de comprar!'),
      findsOneWidget,
    );

    // Toca em Editar na AppBar
    await tester.tap(find.byKey(const Key('btn_editar_medicamento')));
    await tester.pumpAndSettle();

    expect(find.text('Editar Medicamento'), findsOneWidget);

    // Altera o nome para Dipirona Sódica e avança até salvar
    final nomeInput = find.widgetWithText(TextFormField, 'Nome do medicamento *');
    await tester.enterText(nomeInput, 'Dipirona Sódica');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar medicamento'));
    await tester.pumpAndSettle();

    // Verifica que a página de detalhes exibe o nome atualizado
    expect(find.text('Dipirona Sódica'), findsOneWidget);
    expect(repository.store['1']?.nome, 'Dipirona Sódica');
  });

  testWidgets('US3: formata saldo fracionado com vírgula (12,5) e inteiro sem decimais (10) na lista e nos detalhes',
      (tester) async {
    const xaropeBaixo = Medicamento(
      id: 'med-frac',
      nome: 'Xarope Pediátrico',
      forma: FormaMedicamento.liquido,
      doseValor: 2.5,
      doseUnidade: 'ml',
      frequencia: Frequencia.duasVezes,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 4.5,
      estoqueMinimo: 5,
    );
    const medInteiro = Medicamento(
      id: 'med-int',
      nome: 'Vitamina D',
      forma: FormaMedicamento.capsula,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 12, minute: 0)],
      estoqueAtual: 10.0,
      estoqueMinimo: 5,
    );

    final repository = FakeMedicamentoRepository()
      ..store[xaropeBaixo.id] = xaropeBaixo
      ..store[medInteiro.id] = medInteiro;

    await tester.pumpWidget(MaterialApp(home: MedicamentosPage(repository: repository)));
    await tester.pumpAndSettle();

    // Na listagem: estoque baixo fracionado mostra "4,5" (sem "4.5")
    expect(find.textContaining('Restam 4,5 un.'), findsOneWidget);

    // Abre detalhes do xarope (4,5 ml)
    await tester.tap(find.text('Xarope Pediátrico'));
    await tester.pumpAndSettle();
    expect(find.text('4,5 ml'), findsOneWidget);
    expect(
      find.text('Atenção: Restam apenas 4,5 ml. Hora de comprar!'),
      findsOneWidget,
    );

    // Volta e abre detalhes da Vitamina D (10 cápsulas sem ".0")
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vitamina D'));
    await tester.pumpAndSettle();
    expect(find.text('10 cápsulas'), findsOneWidget);
  });

  testWidgets('Sincroniza listagem principal após edições rápidas por modal na tela de detalhes',
      (tester) async {
    final repository = FakeMedicamentoRepository()
      ..store[dipirona.id] = dipirona;

    await tester.pumpWidget(MaterialApp(home: MedicamentosPage(repository: repository)));
    await tester.pumpAndSettle();

    expect(find.textContaining('500 mg'), findsOneWidget);
    expect(find.textContaining('Restam 2 un.'), findsOneWidget);

    await tester.tap(find.text('Dipirona'));
    await tester.pumpAndSettle();

    // Edita estoque rápido (+30 un.)
    await tester.tap(find.byKey(const Key('btn_editar_rapido_estoque')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+30 un.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // Edita dose rápida (1000 mg)
    await tester.tap(find.byKey(const Key('btn_editar_rapido_dose')));
    await tester.pumpAndSettle();
    final doseField = find.widgetWithText(TextFormField, 'Dose / Concentração');
    await tester.enterText(doseField, '1000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // Retorna para a listagem de medicamentos
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.textContaining('1000 mg'), findsOneWidget);
    expect(find.textContaining('Restam'), findsNothing);
  });
}
