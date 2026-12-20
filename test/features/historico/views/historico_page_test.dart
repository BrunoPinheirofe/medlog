import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/checkin/models/checkin.dart';
import 'package:medlog/features/checkin/models/efeito_colateral.dart';
import 'package:medlog/features/checkin/repositories/checkin_repository.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/historico/views/historico_page.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../doses/views/doses_page_test.dart';
import '../../medicamentos/repositories/fake_repository.dart';

class _FakeCheckinRepository implements CheckinRepository {
  final Map<String, Checkin> store = {};

  @override
  Future<void> delete(String id) async {
    store.remove(id);
  }

  @override
  Future<Checkin?> getByData(String dataIso) async => store[dataIso];

  @override
  Future<List<Checkin>> getPeriodo(String dataInicioIso, String dataFimIso) async {
    return store.values
        .where((c) => c.data.compareTo(dataInicioIso) >= 0 && c.data.compareTo(dataFimIso) <= 0)
        .toList();
  }

  @override
  Future<void> save(Checkin checkin) async {
    store[checkin.data] = checkin;
  }
}

void main() {
  testWidgets('Exibe linha do tempo combinando doses tomadas, puladas e resumo do check-in', (tester) async {
    const med = Medicamento(
      id: 'med-1',
      nome: 'Escitalopram',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      estoqueAtual: 20,
      estoqueMinimo: 5,
    );
    final medRepo = FakeMedicamentoRepository()..store[med.id] = med;
    final doseRepo = FakeDoseRepository(medRepo);
    doseRepo.store['r1'] = const RegistroDose(
      id: 'r1',
      medicamentoId: 'med-1',
      data: '2026-10-16',
      horario: TimeOfDay(hour: 8, minute: 0),
      status: StatusDose.tomada,
      registradoEm: 1000,
    );
    doseRepo.store['r2'] = const RegistroDose(
      id: 'r2',
      medicamentoId: 'med-1',
      data: '2026-10-15',
      horario: TimeOfDay(hour: 8, minute: 0),
      status: StatusDose.pulada,
      registradoEm: 2000,
    );

    final checkinRepo = _FakeCheckinRepository();
    checkinRepo.store['2026-10-16'] = const Checkin(
      id: 'c1',
      data: '2026-10-16',
      humor: 4,
      energia: 3,
      notas: 'Dia tranquilo.',
      efeitosColaterais: [
        EfeitoColateral(
          id: 'e1',
          checkinId: 'c1',
          nome: 'Boca seca',
          intensidade: IntensidadeEfeitoColateral.leve,
        ),
      ],
      criadoEm: 1000,
      atualizadoEm: 1000,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoricoPage(
            medicamentoRepository: medRepo,
            doseRepository: doseRepo,
            checkinRepository: checkinRepo,
            relogioHoje: () => DateTime(2026, 10, 16),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hoje • 16/10'), findsOneWidget);
    expect(find.text('Ontem • 15/10'), findsOneWidget);
    expect(find.text('Escitalopram'), findsNWidgets(2));
    expect(find.text('Tomada'), findsOneWidget);
    expect(find.text('Pulada'), findsOneWidget);
    expect(find.textContaining('Humor: Bem'), findsOneWidget);
    expect(find.textContaining('Boca seca (Leve)'), findsOneWidget);
    expect(find.text('Dia tranquilo.'), findsOneWidget);
  });
}
