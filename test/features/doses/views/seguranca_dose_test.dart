import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/doses/domain/seguranca_dose_calculator.dart';
import 'package:medlog/features/doses/doses_page.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../medicamentos/repositories/fake_repository.dart';
import 'doses_page_test.dart';

void main() {
  group('seguranca_dose_calculator', () {
    test('detecta mesmo turno corretamente', () {
      expect(
        mesmoHorarioOuTurno(
          const TimeOfDay(hour: 8, minute: 0),
          const TimeOfDay(hour: 10, minute: 30),
        ),
        isTrue,
      );
      expect(
        mesmoHorarioOuTurno(
          const TimeOfDay(hour: 8, minute: 0),
          const TimeOfDay(hour: 19, minute: 0),
        ),
        isFalse,
      );
    });

    test('detecta horário tardio para estimulante (padrão 17:00)', () {
      expect(
        eHorarioTardioParaEstimulante(const TimeOfDay(hour: 16, minute: 59)),
        isFalse,
      );
      expect(
        eHorarioTardioParaEstimulante(const TimeOfDay(hour: 17, minute: 0)),
        isTrue,
      );
      expect(
        eHorarioTardioParaEstimulante(const TimeOfDay(hour: 21, minute: 30)),
        isTrue,
      );
    });

    test('formata mensagem de dose dupla exatamente conforme PRD', () {
      expect(
        mensagemAlertaDoseDupla('08:15'),
        'Você já registrou esta dose hoje às 08:15! Tem certeza?',
      );
    });
  });

  testWidgets('Exibe aviso vermelho de dose dupla ao tentar tomar novamente e só grava após confirmação', (tester) async {
    const med = Medicamento(
      id: 'med-dupla',
      nome: 'Sertralina',
      forma: FormaMedicamento.comprimido,
      doseValor: 50,
      doseUnidade: 'mg',
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 10,
      estoqueMinimo: 2,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 16),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Marca a dose como tomada pela primeira vez (estoque: 10 -> 9).
    await tester.tap(find.text('Sertralina'));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Tenta registrar novamente pelo menu "Tomar novamente".
    await tester.tap(find.byTooltip('Opções da dose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomar novamente'));
    await tester.pumpAndSettle();

    // Aviso vermelho aparece e estoque ainda está em 9.
    expect(find.byKey(const Key('dialog_dose_dupla')), findsOneWidget);
    expect(
      find.text('Você já registrou esta dose hoje às 08:00! Tem certeza?'),
      findsOneWidget,
    );
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Cancela: não cria dose extra nem baixa estoque.
    await tester.tap(find.byKey(const Key('btn_cancelar_dose_dupla')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);
    expect(find.textContaining('Dose extra registrada às'), findsNothing);

    // Abre novamente e confirma explicitamente.
    await tester.tap(find.byTooltip('Opções da dose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomar novamente'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirmar_dose_dupla')));
    await tester.pumpAndSettle();

    expect(medRepo.store[med.id]!.estoqueAtual, 8);
    expect(find.textContaining('Dose extra registrada às'), findsOneWidget);
  });

  testWidgets('Exibe aviso de estimulante após as 17:00 e exige confirmação antes de registrar', (tester) async {
    const med = Medicamento(
      id: 'med-est',
      nome: 'Lisdexanfetamina',
      forma: FormaMedicamento.capsula,
      doseValor: 30,
      doseUnidade: 'mg',
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 20,
      estoqueMinimo: 5,
      estimulante: true,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 16),
            relogioAgora: () => const TimeOfDay(hour: 18, minute: 30),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Toca para marcar tomada após 17:00 -> mostra aviso de sono.
    await tester.tap(find.text('Lisdexanfetamina'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dialog_estimulante')), findsOneWidget);
    expect(
      find.textContaining(
        'Tomar este medicamento agora pode atrapalhar seu sono. Tem certeza?',
      ),
      findsOneWidget,
    );
    expect(medRepo.store[med.id]!.estoqueAtual, 20);

    // Cancela: não marca nem baixa estoque.
    await tester.tap(find.byKey(const Key('btn_cancelar_estimulante')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 20);

    // Tenta novamente e confirma.
    await tester.tap(find.text('Lisdexanfetamina'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirmar_estimulante')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 19);
  });

  testWidgets('Estimulante antes das 17:00 marca sem exibir diálogo; exatamente às 17:00 exibe diálogo', (tester) async {
    const med = Medicamento(
      id: 'med-est-corte',
      nome: 'Metilfenidato',
      forma: FormaMedicamento.comprimido,
      doseValor: 10,
      doseUnidade: 'mg',
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 10,
      estoqueMinimo: 2,
      estimulante: true,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);
    var agora = const TimeOfDay(hour: 16, minute: 59);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 16),
            relogioAgora: () => agora,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 16:59 -> marca direto sem diálogo (estoque 10 -> 9).
    await tester.tap(find.text('Metilfenidato'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_estimulante')), findsNothing);
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Desfaz dose tomada -> estorna estoque (9 -> 10).
    await tester.tap(find.text('Metilfenidato'));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 10);

    // Exatamente 17:00 -> exibe diálogo.
    agora = const TimeOfDay(hour: 17, minute: 0);
    await tester.tap(find.text('Metilfenidato'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_estimulante')), findsOneWidget);
    expect(medRepo.store[med.id]!.estoqueAtual, 10);
  });

  testWidgets('Registrar dose extra: mesmo turno alerta dose dupla, outro turno não alerta, e remover estorna estoque', (tester) async {
    const med = Medicamento(
      id: 'med-extra',
      nome: 'Bupropiona',
      forma: FormaMedicamento.comprimido,
      doseValor: 150,
      doseUnidade: 'mg',
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 10,
      estoqueMinimo: 2,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);
    var agora = const TimeOfDay(hour: 10, minute: 0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 16),
            relogioAgora: () => agora,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Toma dose das 08:00 (turno manhã, estoque 10 -> 9).
    await tester.tap(find.text('Bupropiona'));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Tenta registrar dose extra às 10:00 (mesmo turno) -> exibe alerta de dose dupla.
    await tester.tap(find.text('Registrar dose extra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bupropiona').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_dose_dupla')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_cancelar_dose_dupla')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Registra dose extra às 15:00 (outro turno) -> registra direto (estoque 9 -> 8).
    agora = const TimeOfDay(hour: 15, minute: 0);
    await tester.tap(find.text('Registrar dose extra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bupropiona').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_dose_dupla')), findsNothing);
    expect(medRepo.store[med.id]!.estoqueAtual, 8);
    expect(find.text('Dose extra registrada às 15:00'), findsOneWidget);

    // Remove dose extra -> estorna estoque (8 -> 9).
    await tester.tap(find.byTooltip('Remover dose extra'));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);
    expect(find.text('Dose extra registrada às 15:00'), findsNothing);
  });

  testWidgets('Combina dose dupla + estimulante após 17:00 exigindo ambas as confirmações', (tester) async {
    const med = Medicamento(
      id: 'med-combo',
      nome: 'Ritalina',
      forma: FormaMedicamento.comprimido,
      doseValor: 10,
      doseUnidade: 'mg',
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 10,
      estoqueMinimo: 2,
      estimulante: true,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 16),
            relogioAgora: () => const TimeOfDay(hour: 19, minute: 0),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Primeira tomada às 19:00 -> pede confirmação de estimulante (estoque 10 -> 9).
    await tester.tap(find.text('Ritalina'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_estimulante')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_confirmar_estimulante')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // "Tomar novamente" às 19:00 -> pede dose dupla e depois estimulante.
    await tester.tap(find.byTooltip('Opções da dose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomar novamente'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_dose_dupla')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_confirmar_dose_dupla')));
    await tester.pumpAndSettle();

    // Se cancelar o aviso de estimulante, não grava dose extra nem baixa estoque.
    expect(find.byKey(const Key('dialog_estimulante')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_cancelar_estimulante')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 9);

    // Confirmando ambos: grava dose extra e baixa estoque (9 -> 8).
    await tester.tap(find.byTooltip('Opções da dose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomar novamente'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirmar_dose_dupla')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirmar_estimulante')));
    await tester.pumpAndSettle();
    expect(medRepo.store[med.id]!.estoqueAtual, 8);
    expect(find.text('Dose extra registrada às 19:00'), findsOneWidget);
  });
}
