import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide TimeOfDay;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:medlog/core/services/alarme_inapp_service.dart';
import 'package:medlog/core/services/alarme_scheduler.dart';
import 'package:medlog/core/services/notification_service.dart';
import 'package:medlog/features/alarme/views/alarme_page.dart';
import 'package:medlog/features/doses/models/registro_dose.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../../core/services/notificacao_acoes_router_test.dart'
    show FakeConfigRepo, FakeDoseRepo, FakeMedRepo;
import '../../../core/services/notification_service_test.dart' show FakeCanal;

class FakeTocaSom implements AlarmeTocaSom {
  final tocados = <String>[];
  final paragens = <int>[];

  @override
  Future<void> tocar(String somId) async => tocados.add(somId);

  @override
  Future<void> parar() async => paragens.add(paragens.length);
}

Medicamento _med(String id, String nome) => Medicamento(
      id: id,
      nome: nome,
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.personalizado,
      horarios: const [mui.TimeOfDay(hour: 8, minute: 0)],
      doseValor: 2,
      doseUnidade: 'comprimidos',
    );

void main() {
  testWidgets('tela mostra doses do grupo e registra "Tomei" encerrando a tela',
      (tester) async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona'), _med('m2', 'Sertralina')]);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
    );
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: scheduler,
    );
    final tocaSom = FakeTocaSom();

    await service.verificarAgora(
      agora: DateTime(2027, 2, 3, 8, 1),
    );
    expect(service.disparoAtivo, isNotNull);

    await tester.pumpWidget(
      MaterialApp(home: _PortaDeEntrada(service: service, tocaSom: tocaSom)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hora do seu medicamento'), findsOneWidget);
    expect(find.text('Dipirona'), findsOneWidget);
    expect(find.text('Sertralina'), findsOneWidget);
    expect(find.text('2 comprimidos'), findsNWidgets(2));
    expect(tocaSom.tocados, contains('padrao'));

    await tester.tap(find.byKey(const Key('btn_tomei_alarme')));
    await tester.pumpAndSettle();

    expect(tocaSom.paragens, isNotEmpty);
    expect(
      doseRepo.registros.values.every((r) => r.status == StatusDose.tomada),
      isTrue,
    );
    final tela = find.byType(AlarmePage);
    expect(tela, findsNothing); // tela encerrada após a ação
  });

  testWidgets('botão "Adiar 15 min" reagenda e encerra sem registrar dose',
      (tester) async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
    );
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: scheduler,
    );

    await service.verificarAgora(agora: DateTime(2027, 2, 3, 8, 1));

    await tester.pumpWidget(
      MaterialApp(home: _PortaDeEntrada(service: service, tocaSom: FakeTocaSom())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_adiar_alarme')));
    await tester.pumpAndSettle();

    expect(doseRepo.registros, isEmpty); // nada registrado
    expect(canal.agendados, isNotEmpty); // cadeia reagendada
    expect(find.byType(AlarmePage), findsNothing);
  });

  testWidgets('botão "Pular dose" para o som, registra pulada e encerra a tela',
      (tester) async {
    final canal = FakeCanal();
    final medRepo = FakeMedRepo([_med('m1', 'Dipirona')]);
    final doseRepo = FakeDoseRepo();
    final configRepo = FakeConfigRepo();
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
    );
    final service = AlarmeInappService(
      medicamentoRepository: medRepo,
      doseRepository: doseRepo,
      alarmeConfigRepository: configRepo,
      scheduler: scheduler,
    );
    final tocaSom = FakeTocaSom();

    await service.verificarAgora(agora: DateTime(2027, 2, 3, 8, 1));

    await tester.pumpWidget(
      MaterialApp(home: _PortaDeEntrada(service: service, tocaSom: tocaSom)),
    );
    await tester.pumpAndSettle();

    expect(tocaSom.tocados, contains('padrao'));
    final paragensAntes = tocaSom.paragens.length;

    await tester.tap(find.byKey(const Key('btn_pular_alarme')));
    await tester.pumpAndSettle();

    expect(tocaSom.paragens.length, greaterThan(paragensAntes));
    expect(doseRepo.registros.values.single.status, StatusDose.pulada);
    expect(canal.agendados, isEmpty);
    expect(canal.cancelados, hasLength(13));
    expect(find.byType(AlarmePage), findsNothing);
  });
}

/// Abre o `/alarme` em tela cheia como a UI real faz ao disparar a vigia.
class _PortaDeEntrada extends StatelessWidget {
  const _PortaDeEntrada({required this.service, required this.tocaSom});

  final AlarmeInappService service;
  final FakeTocaSom tocaSom;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).push(
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (context, animation, secondaryAnimation) => AlarmePage(
                service: service,
                tocaSom: tocaSom,
              ),
            ),
          );
        });
        return const Scaffold(body: Center(child: Text('Hoje')));
      },
    );
  }
}
