import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/features/alarme/bloc/alarme_config_bloc.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository.dart';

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
}
