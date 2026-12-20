import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/core/services/alarme_scheduler.dart';
import 'package:medlog/core/services/notification_service.dart';
import 'package:medlog/features/alarme/bloc/alarme_config_bloc.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';

import '../../../core/services/notificacao_acoes_router_test.dart'
    show FakeDoseRepo, FakeMedRepo;
import '../../../core/services/notification_service_test.dart' show FakeCanal;

class FakeConfigRepoMem implements AlarmeConfigRepository {
  FakeConfigRepoMem(this._config, {this.falhar = false});
  AlarmeConfig _config;
  bool falhar;

  @override
  Future<AlarmeConfig> carregar() async {
    if (falhar) throw StateError('banco indisponível');
    return _config;
  }

  @override
  Future<void> salvar(AlarmeConfig config) async {
    if (falhar) throw StateError('banco indisponível');
    _config = config;
  }
}

void main() {
  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'carrega defaults do repositório',
    build: () => AlarmeConfigBloc(repositorio: FakeConfigRepoMem(const AlarmeConfig())),
    act: (bloc) => bloc.add(CarregarConfig()),
    expect: () => [
      isA<AlarmeConfigState>().having((s) => s.status, 'status', AlarmeConfigStatus.carregando),
      isA<AlarmeConfigState>()
          .having((s) => s.config.som, 'som', 'padrao')
          .having((s) => s.config.habilitado, 'habilitado', isTrue)
          .having((s) => s.status, 'status', AlarmeConfigStatus.carregado),
    ],
  );

  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'AlternarSom desliga e religa o som persistindo',
    build: () => AlarmeConfigBloc(repositorio: FakeConfigRepoMem(const AlarmeConfig())),
    act: (bloc) => bloc..add(AlternarSom())..add(AlternarSom()),
    expect: () => [
      isA<AlarmeConfigState>().having((s) => s.config.habilitado, 'habilitado', isFalse),
      isA<AlarmeConfigState>().having((s) => s.config.habilitado, 'habilitado', isTrue),
    ],
  );

  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'AlterarSom troca o som selecionado',
    build: () => AlarmeConfigBloc(repositorio: FakeConfigRepoMem(const AlarmeConfig())),
    act: (bloc) => bloc.add(AlterarSom('sino')),
    expect: () => [
      isA<AlarmeConfigState>()
          .having((s) => s.config.som, 'som', 'sino')
          .having((s) => s.config.habilitado, 'habilitado', isTrue),
    ],
  );

  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'AlterarMinutosAdiamento atualiza o tempo de adiamento',
    build: () => AlarmeConfigBloc(repositorio: FakeConfigRepoMem(const AlarmeConfig())),
    act: (bloc) => bloc.add(const AlterarMinutosAdiamento(30)),
    expect: () => [
      isA<AlarmeConfigState>()
          .having((s) => s.config.minutosAdiamento, 'minutosAdiamento', 30),
    ],
  );

  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'AlternarVibracao alterna o estado da vibracao',
    build: () => AlarmeConfigBloc(repositorio: FakeConfigRepoMem(const AlarmeConfig())),
    act: (bloc) => bloc..add(const AlternarVibracao())..add(const AlternarVibracao()),
    expect: () => [
      isA<AlarmeConfigState>()
          .having((s) => s.config.vibracaoHabilitada, 'vibracaoHabilitada', isFalse),
      isA<AlarmeConfigState>()
          .having((s) => s.config.vibracaoHabilitada, 'vibracaoHabilitada', isTrue),
    ],
  );

  blocTest<AlarmeConfigBloc, AlarmeConfigState>(
    'erro do repositório degrada sem crash: marca status erro e mantém config',
    build: () => AlarmeConfigBloc(
      repositorio: FakeConfigRepoMem(const AlarmeConfig(som: 'suave'), falhar: true),
    ),
    act: (bloc) => bloc.add(AlterarSom('sino')),
    expect: () => [
      isA<AlarmeConfigState>()
          .having((s) => s.status, 'status', AlarmeConfigStatus.erro)
          .having((s) => s.erro, 'erro', isNotNull)
    ],
  );

  test('AlterarSom e AlternarSom reagendam usando a config recém-salva', () async {
    final canal = FakeCanal();
    final repo = FakeConfigRepoMem(const AlarmeConfig());
    final medRepo = FakeMedRepo([
      const Medicamento(
        id: 'm1',
        nome: 'Dipirona',
        forma: FormaMedicamento.comprimido,
        frequencia: Frequencia.personalizado,
        horarios: [TimeOfDay(hour: 23, minute: 59)],
      ),
    ]);
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: FakeDoseRepo(),
      alarmeConfigRepository: repo,
    );
    final bloc = AlarmeConfigBloc(repositorio: repo, scheduler: scheduler);

    bloc.add(const AlterarSom('sino'));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(canal.agendados, isNotEmpty);
    expect(canal.agendados.last.som, 'sino');
    expect(canal.agendados.last.comSom, isTrue);

    canal.agendados.clear();
    bloc.add(const AlternarSom());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(canal.agendados, isNotEmpty);
    expect(canal.agendados.last.comSom, isFalse);

    await bloc.close();
  });

  test('AlternarAlertasCriticos repassa flag para AlarmeScheduler e usa canal Android crítico', () async {
    final canal = FakeCanal();
    final repo = FakeConfigRepoMem(const AlarmeConfig());
    final medRepo = FakeMedRepo([
      const Medicamento(
        id: 'm1',
        nome: 'Dipirona',
        forma: FormaMedicamento.comprimido,
        frequencia: Frequencia.personalizado,
        horarios: [TimeOfDay(hour: 23, minute: 59)],
      ),
    ]);
    final scheduler = AlarmeScheduler(
      service: NotificationService(canal: canal),
      medicamentoRepository: medRepo,
      doseRepository: FakeDoseRepo(),
      alarmeConfigRepository: repo,
    );
    final bloc = AlarmeConfigBloc(repositorio: repo, scheduler: scheduler);

    bloc.add(const AlternarAlertasCriticos());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.config.alertasCriticos, isTrue);
    expect(canal.agendados, isNotEmpty);
    expect(canal.agendados.last.alertasCriticos, isTrue);
    expect(
      NotificacoesPluginCanal.canalIdPara(
        comSom: true,
        som: 'padrao',
        alertasCriticos: true,
      ),
      'alarme_doses_padrao_critico',
    );
    expect(
      NotificacoesPluginCanal.canalIdPara(
        comSom: false,
        som: 'padrao',
        alertasCriticos: true,
      ),
      'alarme_doses_silencioso_critico',
    );

    await bloc.close();
  });
}
