import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/features/checkin/bloc/checkin_bloc.dart';
import 'package:medlog/features/checkin/bloc/checkin_event.dart';
import 'package:medlog/features/checkin/bloc/checkin_state.dart';
import 'package:medlog/features/checkin/models/checkin.dart';
import 'package:medlog/features/checkin/models/efeito_colateral.dart';
import 'package:medlog/features/checkin/repositories/checkin_repository.dart';

class FakeCheckinRepository implements CheckinRepository {
  final Map<String, Checkin> _armazenamento = {};
  bool deveFalhar = false;

  FakeCheckinRepository([List<Checkin> iniciais = const []]) {
    for (final c in iniciais) {
      _armazenamento[c.data] = c;
    }
  }

  @override
  Future<Checkin?> getByData(String dataIso) async {
    if (deveFalhar) throw Exception('Falha de leitura');
    return _armazenamento[dataIso];
  }

  @override
  Future<List<Checkin>> getPeriodo(String dataInicioIso, String dataFimIso) async {
    if (deveFalhar) throw Exception('Falha de leitura');
    return _armazenamento.values
        .where((c) => c.data.compareTo(dataInicioIso) >= 0 && c.data.compareTo(dataFimIso) <= 0)
        .toList();
  }

  @override
  Future<void> save(Checkin checkin) async {
    if (deveFalhar) throw Exception('Falha de gravação');
    _armazenamento[checkin.data] = checkin;
  }

  @override
  Future<void> delete(String id) async {
    if (deveFalhar) throw Exception('Falha de deleção');
    _armazenamento.removeWhere((_, c) => c.id == id);
  }
}

void main() {
  final dataTeste = DateTime(2026, 11, 3);
  const dataIso = '2026-11-03';

  group('CheckinBloc', () {
    test('estado inicial está correto', () {
      final bloc = CheckinBloc(
        repository: FakeCheckinRepository(),
        dataInicial: dataTeste,
      );
      expect(bloc.state.status, CheckinStatus.inicial);
      expect(bloc.state.dataSelecionada, dataTeste);
      expect(bloc.state.checkin.data, dataIso);
      expect(bloc.state.houveAlteracoes, isFalse);
    });

    blocTest<CheckinBloc, CheckinState>(
      'carrega checkin existente da data',
      build: () => CheckinBloc(
        repository: FakeCheckinRepository([
          Checkin(
            id: 'chk-1',
            data: dataIso,
            humor: 4,
            ansiedade: 2,
            criadoEm: 1000,
            atualizadoEm: 1000,
          ),
        ]),
        dataInicial: dataTeste,
      ),
      act: (bloc) => bloc.add(CarregarCheckin(dataTeste)),
      expect: () => [
        isA<CheckinState>().having((s) => s.status, 'status', CheckinStatus.carregando),
        isA<CheckinState>()
            .having((s) => s.status, 'status', CheckinStatus.pronto)
            .having((s) => s.checkin.humor, 'humor', 4)
            .having((s) => s.checkin.ansiedade, 'ansiedade', 2),
      ],
    );

    blocTest<CheckinBloc, CheckinState>(
      'alterar métrica marca alteração e permite toggle para nulo',
      build: () => CheckinBloc(
        repository: FakeCheckinRepository(),
        dataInicial: dataTeste,
      ),
      act: (bloc) {
        bloc.add(const AlterarHumor(4));
        bloc.add(const AlterarHumor(4)); // toggle desmarca
      },
      expect: () => [
        isA<CheckinState>()
            .having((s) => s.checkin.humor, 'humor', 4)
            .having((s) => s.houveAlteracoes, 'houveAlteracoes', isTrue),
        isA<CheckinState>()
            .having((s) => s.checkin.humor, 'humor', isNull)
            .having((s) => s.houveAlteracoes, 'houveAlteracoes', isTrue),
      ],
    );

    blocTest<CheckinBloc, CheckinState>(
      'adiciona, atualiza intensidade e remove efeito colateral',
      build: () => CheckinBloc(
        repository: FakeCheckinRepository(),
        dataInicial: dataTeste,
      ),
      act: (bloc) {
        bloc.add(const AlternarEfeitoColateral(
          nome: 'Náusea',
          intensidade: IntensidadeEfeitoColateral.leve,
        ));
        bloc.add(const AlternarEfeitoColateral(
          nome: 'Náusea',
          intensidade: IntensidadeEfeitoColateral.forte,
        ));
        bloc.add(const RemoverEfeitoColateral('Náusea'));
      },
      expect: () => [
        isA<CheckinState>().having(
          (s) => s.checkin.efeitosColaterais.first.intensidade,
          'intensidade',
          IntensidadeEfeitoColateral.leve,
        ),
        isA<CheckinState>().having(
          (s) => s.checkin.efeitosColaterais.first.intensidade,
          'intensidade',
          IntensidadeEfeitoColateral.forte,
        ),
        isA<CheckinState>().having(
          (s) => s.checkin.efeitosColaterais,
          'efeitosColaterais',
          isEmpty,
        ),
      ],
    );

    blocTest<CheckinBloc, CheckinState>(
      'salva checkin com sucesso persistindo no repositório',
      build: () => CheckinBloc(
        repository: FakeCheckinRepository(),
        dataInicial: dataTeste,
      ),
      act: (bloc) {
        bloc.add(const AlterarHumor(5));
        bloc.add(const SalvarCheckin());
      },
      expect: () => [
        isA<CheckinState>().having((s) => s.checkin.humor, 'humor', 5),
        isA<CheckinState>().having((s) => s.status, 'status', CheckinStatus.salvando),
        isA<CheckinState>()
            .having((s) => s.status, 'status', CheckinStatus.salvoSucesso)
            .having((s) => s.houveAlteracoes, 'houveAlteracoes', isFalse)
            .having((s) => s.mensagemSucesso, 'mensagemSucesso', isNotNull),
      ],
    );

    blocTest<CheckinBloc, CheckinState>(
      'emite falha se repositório der erro no salvamento',
      build: () {
        final repo = FakeCheckinRepository();
        repo.deveFalhar = true;
        return CheckinBloc(
          repository: repo,
          dataInicial: dataTeste,
        );
      },
      act: (bloc) => bloc.add(const SalvarCheckin()),
      expect: () => [
        isA<CheckinState>().having((s) => s.status, 'status', CheckinStatus.salvando),
        isA<CheckinState>()
            .having((s) => s.status, 'status', CheckinStatus.falha)
            .having((s) => s.mensagemErro, 'mensagemErro', isNotNull),
      ],
    );
  });
}
