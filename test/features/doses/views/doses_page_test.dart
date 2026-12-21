import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/doses/doses_page.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/doses/repositories/dose_repository.dart';
import 'package:medlog/features/medicamentos/domain/estoque_dose_calculator.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../medicamentos/repositories/fake_repository.dart';

class FakeDoseRepository implements DoseRepository {
  FakeDoseRepository(this.medRepo);

  final FakeMedicamentoRepository medRepo;
  final Map<String, RegistroDose> store = {};
  int _seq = 0;

  @override
  Future<List<RegistroDose>> getByData(String dataIso) async {
    return store.values.where((r) => r.data == dataIso).toList();
  }

  @override
  Future<List<RegistroDose>> getPeriodo(String dataInicioIso, String dataFimIso) async {
    return store.values
        .where((r) => r.data.compareTo(dataInicioIso) >= 0 && r.data.compareTo(dataFimIso) <= 0)
        .toList();
  }

  @override
  Future<void> registrarStatusDose({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
    required StatusDose novoStatus,
  }) async {
    final id = RegistroDose.gerarIdAgendado(dataIso, medicamento.id, horario);
    final existente = store[id];
    final anterior = existente?.status ?? StatusDose.pendente;
    final silenciadaAnterior = existente?.silenciada ?? false;
    final consumidoAnterior = existente?.estoqueConsumido ?? 0.0;
    if (anterior == novoStatus) return;

    double novoConsumido = 0.0;
    final medAtual = medRepo.store[medicamento.id];
    if (medAtual != null) {
      if (anterior != StatusDose.tomada && novoStatus == StatusDose.tomada) {
        final dosePadrao = quantidadeConsumidaPorDose(medicamento);
        novoConsumido = math.max(0.0, math.min(dosePadrao, medAtual.estoqueAtual));
        medRepo.store[medicamento.id] = medAtual.copyWith(
          estoqueAtual: math.max(0.0, medAtual.estoqueAtual - novoConsumido),
        );
      } else if (anterior == StatusDose.tomada && novoStatus != StatusDose.tomada) {
        final valorEstorno = consumidoAnterior > 0
            ? consumidoAnterior
            : (medAtual.estoqueAtual > 0 ? quantidadeConsumidaPorDose(medicamento) : 0.0);
        medRepo.store[medicamento.id] = medAtual.copyWith(
          estoqueAtual: medAtual.estoqueAtual + valorEstorno,
        );
      }
    }

    if (novoStatus == StatusDose.pendente && !silenciadaAnterior) {
      store.remove(id);
    } else {
      store[id] = RegistroDose(
        id: id,
        medicamentoId: medicamento.id,
        data: dataIso,
        horario: horario,
        status: novoStatus,
        silenciada: silenciadaAnterior,
        extra: false,
        estoqueConsumido: novoConsumido,
        registradoEm: ++_seq,
      );
    }
  }

  @override
  Future<void> registrarSilenciarDose({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
    required bool silenciada,
  }) async {
    final id = RegistroDose.gerarIdAgendado(dataIso, medicamento.id, horario);
    final existente = store[id];
    final statusAtual = existente?.status ?? StatusDose.pendente;
    final consumidoAtual = existente?.estoqueConsumido ?? 0.0;
    if (statusAtual == StatusDose.pendente && !silenciada) {
      store.remove(id);
    } else {
      store[id] = RegistroDose(
        id: id,
        medicamentoId: medicamento.id,
        data: dataIso,
        horario: horario,
        status: statusAtual,
        silenciada: silenciada,
        extra: false,
        estoqueConsumido: consumidoAtual,
        registradoEm: ++_seq,
      );
    }
  }

  @override
  Future<void> registrarDoseExtra({
    required Medicamento medicamento,
    required String dataIso,
    required TimeOfDay horario,
  }) async {
    final id = 'extra_${++_seq}_${medicamento.id}';
    double consumido = 0.0;
    final medAtual = medRepo.store[medicamento.id];
    if (medAtual != null) {
      final dosePadrao = quantidadeConsumidaPorDose(medicamento);
      consumido = math.max(0.0, math.min(dosePadrao, medAtual.estoqueAtual));
      medRepo.store[medicamento.id] = medAtual.copyWith(
        estoqueAtual: math.max(0.0, medAtual.estoqueAtual - consumido),
      );
    }
    store[id] = RegistroDose(
      id: id,
      medicamentoId: medicamento.id,
      data: dataIso,
      horario: horario,
      status: StatusDose.tomada,
      extra: true,
      estoqueConsumido: consumido,
      registradoEm: _seq,
    );
  }

  @override
  Future<void> removerDoseExtra({
    required String registroId,
    required String medicamentoId,
  }) async {
    final removido = store.remove(registroId);
    if (removido != null) {
      final medAtual = medRepo.store[medicamentoId];
      if (medAtual != null && removido.estoqueConsumido > 0) {
        medRepo.store[medicamentoId] = medAtual.copyWith(
          estoqueAtual: medAtual.estoqueAtual + removido.estoqueConsumido,
        );
      }
    }
  }
}

void main() {
  const losartana = Medicamento(
    id: 'med-1',
    nome: 'Losartana',
    forma: FormaMedicamento.comprimido,
    doseValor: 50,
    doseUnidade: 'mg',
    frequencia: Frequencia.duasVezes,
    horarios: [TimeOfDay(hour: 7, minute: 0), TimeOfDay(hour: 19, minute: 0)],
    estoqueAtual: 10,
    estoqueMinimo: 3,
  );

  const dipironaSos = Medicamento(
    id: 'med-2',
    nome: 'Dipirona SOS',
    forma: FormaMedicamento.gota,
    frequencia: Frequencia.quandoNecessario,
    horarios: [],
    estoqueAtual: 5,
    estoqueMinimo: 2,
  );

  testWidgets(
      'Exibe grupos de horário, permite marcar dose tomada, silenciar apenas uma dose e registrar dose extra',
      (tester) async {
    final medRepo = FakeMedicamentoRepository()
      ..store[losartana.id] = losartana
      ..store[dipironaSos.id] = dipironaSos;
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

    // Horários agendados da Losartana estão visíveis
    expect(find.text('07:00'), findsOneWidget);
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('Losartana'), findsNWidgets(2));

    // Toca na primeira dose de Losartana (07:00) para marcar como tomada
    await tester.tap(find.text('Losartana').first);
    await tester.pumpAndSettle();

    expect(medRepo.store['med-1']!.estoqueAtual, 9);
    // O ícone de comprimido continua visível nas duas doses de Losartana + badge de check
    expect(find.byIcon(Icons.medication), findsNWidgets(2));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    // Silencia apenas a primeira dose (07:00); a de 19:00 permanece ativa
    await tester.tap(find.byTooltip('Silenciar esta dose').first);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Ativar alarme da dose'), findsOneWidget);
    expect(find.byTooltip('Silenciar esta dose'), findsOneWidget);

    // Registra uma dose extra (Quando necessário)
    await tester.tap(find.text('Registrar dose extra'));
    await tester.pumpAndSettle();

    expect(find.text('Dipirona SOS'), findsOneWidget);
    expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
    await tester.tap(find.text('Dipirona SOS'));
    await tester.pumpAndSettle();

    // Verifica que a dose extra foi exibida com o ícone de gotas e descontou do estoque
    expect(find.textContaining('Dose extra registrada às'), findsOneWidget);
    expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
    expect(medRepo.store['med-2']!.estoqueAtual, 4);
  });

  testWidgets(
      'Não exibe doses em dias anteriores ao início do tratamento nem após o término de tratamento temporário',
      (tester) async {
    final antibiotico = Medicamento(
      id: 'med-temp',
      nome: 'Amoxicilina',
      forma: FormaMedicamento.comprimido,
      usoContinuo: false,
      duracaoDias: 2,
      dataInicio: DateTime(2026, 10, 15), // Ativo apenas em 15/10 e 16/10
      frequencia: Frequencia.umaVez,
      horarios: const [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 10,
      estoqueMinimo: 2,
    );

    final medRepo = FakeMedicamentoRepository()
      ..store[antibiotico.id] = antibiotico;
    final doseRepo = FakeDoseRepository(medRepo);
    // Mesmo que houvesse um registro salvo no dia 14 (anterior ao início em 15/10),
    // a dose não deve aparecer antes do início do tratamento.
    await doseRepo.registrarStatusDose(
      medicamento: antibiotico,
      dataIso: '2026-10-14',
      horario: const TimeOfDay(hour: 8, minute: 0),
      novoStatus: StatusDose.tomada,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 15),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Em 15/10 (início): aparece
    expect(find.text('Amoxicilina'), findsOneWidget);

    // Seleciona 14/10 (antes do início): não deve aparecer
    await tester.tap(find.text('14'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Amoxicilina'), findsNothing);

    // Seleciona 16/10 (2º e último dia): aparece
    await tester.tap(find.text('16'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Amoxicilina'), findsOneWidget);

    // Seleciona 17/10 (após os 2 dias de duração): não deve aparecer
    await tester.tap(find.text('17'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Amoxicilina'), findsNothing);
  });

  testWidgets(
      'US1: exibe banner de estoque baixo quando estoqueAtual <= estoqueMinimo e dispara ao tomar dose',
      (tester) async {
    const medNoLimite = Medicamento(
      id: 'med-lim',
      nome: 'Atenolol',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 6, // Inicialmente acima do mínimo (5)
      estoqueMinimo: 5,
    );

    final medRepo = FakeMedicamentoRepository()
      ..store[medNoLimite.id] = medNoLimite;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 19),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Com estoque 6 e mínimo 5, nenhum banner é exibido
    expect(find.byKey(const ValueKey('banner_estoque_baixo_med-lim')), findsNothing);

    // Marca a dose de 08:00 como tomada -> estoque cai de 6 para 5 (igual ao mínimo)
    await tester.tap(find.text('Atenolol'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('banner_estoque_baixo_med-lim')), findsOneWidget);
    expect(
      find.text('Atenção: Restam apenas 5 comprimidos. Hora de comprar!'),
      findsOneWidget,
    );
  });

  testWidgets(
      'US2: exibe banner para tratamento temporário quando estoque não cobre doses restantes até dataFim',
      (tester) async {
    final medTemporario = Medicamento(
      id: 'med-temp-curto',
      nome: 'Cefalexina',
      forma: FormaMedicamento.capsula,
      usoContinuo: false,
      duracaoDias: 3, // 3 dias * 2 doses/dia = 6 cápsulas necessárias
      dataInicio: DateTime(2026, 10, 19),
      frequencia: Frequencia.duasVezes,
      horarios: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      estoqueAtual: 4, // > estoqueMinimo (2), mas insuficiente para 6 doses
      estoqueMinimo: 2,
    );

    final medRepo = FakeMedicamentoRepository()
      ..store[medTemporario.id] = medTemporario;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 19),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('banner_estoque_baixo_med-temp-curto')),
      findsOneWidget,
    );
    expect(
      find.text('Atenção: Restam apenas 4 cápsulas. Hora de comprar!'),
      findsOneWidget,
    );
  });

  testWidgets(
      'US3: ordena múltiplos banners pelo mais urgente e remove o banner após repor o estoque no detalhe',
      (tester) async {
    const medMenosUrgente = Medicamento(
      id: 'med-a',
      nome: 'Paracetamol',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 9, minute: 0)],
      estoqueAtual: 4, // folga = 4 - 5 = -1
      estoqueMinimo: 5,
    );
    const medMaisUrgente = Medicamento(
      id: 'med-b',
      nome: 'Escitalopram',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 10, minute: 0)],
      estoqueAtual: 1, // folga = 1 - 5 = -4 (mais urgente)
      estoqueMinimo: 5,
    );

    final medRepo = FakeMedicamentoRepository()
      ..store[medMenosUrgente.id] = medMenosUrgente
      ..store[medMaisUrgente.id] = medMaisUrgente;
    final doseRepo = FakeDoseRepository(medRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: DateTime(2026, 10, 19),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bannerMaisUrgente = find.byKey(const ValueKey('banner_estoque_baixo_med-b'));
    final bannerMenosUrgente = find.byKey(const ValueKey('banner_estoque_baixo_med-a'));
    expect(bannerMaisUrgente, findsOneWidget);
    expect(bannerMenosUrgente, findsOneWidget);
    expect(
      find.text('Atenção: Resta apenas 1 comprimido. Hora de comprar!'),
      findsOneWidget,
    );
    expect(
      find.text('Atenção: Restam apenas 4 comprimidos. Hora de comprar!'),
      findsOneWidget,
    );

    // Verifica que o mais urgente (med-b) é renderizado acima do menos urgente (med-a)
    expect(
      tester.getTopLeft(bannerMaisUrgente).dy,
      lessThan(tester.getTopLeft(bannerMenosUrgente).dy),
    );

    // Toca no banner de Escitalopram para abrir DetalheMedicamentoPage e repor estoque (+30 un.)
    await tester.tap(bannerMaisUrgente);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_editar_rapido_estoque')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('+30 un.'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // Volta para a tela Hoje
    await tester.pageBack();
    await tester.pumpAndSettle();

    // O banner de Escitalopram (agora com 31 comprimidos) desapareceu sem reiniciar o app
    expect(bannerMaisUrgente, findsNothing);
    expect(bannerMenosUrgente, findsOneWidget);
  });

  testWidgets('Navegação de datas livre: seletor de mês, semanas e botão Hoje', (tester) async {
    final medRepo = FakeMedicamentoRepository();
    final doseRepo = FakeDoseRepository(medRepo);
    final hoje = DateTime(2026, 10, 16);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosesPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            dataInicial: hoje,
            relogioHoje: () => hoje,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Em hoje: exibe mês/ano e esconde o botão rápido "Hoje".
    expect(find.text('Outubro 2026'), findsOneWidget);
    expect(find.byKey(const Key('btn_voltar_hoje')), findsNothing);

    // Avança para a próxima semana: botão "Hoje" aparece.
    await tester.tap(find.byKey(const Key('btn_proxima_semana')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('btn_voltar_hoje')), findsOneWidget);

    // Volta para hoje pelo botão rápido.
    await tester.tap(find.byKey(const Key('btn_voltar_hoje')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('btn_voltar_hoje')), findsNothing);

    // Abre o seletor de data/mês livre e escolhe outra data.
    await tester.tap(find.byKey(const Key('btn_selecionar_data_hoje')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });
}
