import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/core/database/app_database.dart';
import 'package:medlog/features/checkin/models/checkin.dart';
import 'package:medlog/features/checkin/models/efeito_colateral.dart';
import 'package:medlog/features/checkin/repositories/checkin_repository_sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late CheckinRepositorySqflite repository;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: AppDatabase.databaseVersion,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) => AppDatabase.createSchema(db),
      ),
    );
    repository = CheckinRepositorySqflite(databaseProvider: () async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('retorna null quando não há check-in na data', () async {
    final res = await repository.getByData('2026-11-03');
    expect(res, isNull);
  });

  test('salva e recupera check-in completo com métricas e efeitos colaterais', () async {
    final checkin = Checkin(
      id: 'chk-1',
      data: '2026-11-03',
      humor: 4,
      ansiedade: 2,
      foco: 5,
      energia: 3,
      qualidadeSono: 4,
      notas: 'Me senti focado à tarde',
      efeitosColaterais: const [
        EfeitoColateral(
          id: 'ef-1',
          checkinId: 'chk-1',
          nome: 'Boca seca',
          intensidade: IntensidadeEfeitoColateral.leve,
        ),
        EfeitoColateral(
          id: 'ef-2',
          checkinId: 'chk-1',
          nome: 'Palpitação',
          intensidade: IntensidadeEfeitoColateral.medio,
        ),
      ],
      criadoEm: 1000,
      atualizadoEm: 1000,
    );

    await repository.save(checkin);

    final recuperado = await repository.getByData('2026-11-03');
    expect(recuperado, isNotNull);
    expect(recuperado!.id, 'chk-1');
    expect(recuperado.humor, 4);
    expect(recuperado.ansiedade, 2);
    expect(recuperado.foco, 5);
    expect(recuperado.energia, 3);
    expect(recuperado.qualidadeSono, 4);
    expect(recuperado.notas, 'Me senti focado à tarde');
    expect(recuperado.efeitosColaterais, hasLength(2));
    expect(recuperado.efeitosColaterais.first.nome, 'Boca seca');
    expect(recuperado.efeitosColaterais.first.intensidade, IntensidadeEfeitoColateral.leve);
  });

  test('atualiza check-in existente na mesma data substituindo efeitos colaterais', () async {
    final checkin1 = Checkin(
      id: 'chk-1',
      data: '2026-11-03',
      humor: 3,
      efeitosColaterais: const [
        EfeitoColateral(
          id: 'ef-1',
          checkinId: 'chk-1',
          nome: 'Náusea',
          intensidade: IntensidadeEfeitoColateral.forte,
        ),
      ],
      criadoEm: 1000,
      atualizadoEm: 1000,
    );
    await repository.save(checkin1);

    final checkin2 = checkin1.copyWith(
      humor: () => 5,
      efeitosColaterais: const [
        EfeitoColateral(
          id: 'ef-2',
          checkinId: 'chk-1',
          nome: 'Tontura',
          intensidade: IntensidadeEfeitoColateral.leve,
        ),
      ],
      atualizadoEm: 2000,
    );
    await repository.save(checkin2);

    final atualizado = await repository.getByData('2026-11-03');
    expect(atualizado, isNotNull);
    expect(atualizado!.humor, 5);
    expect(atualizado.efeitosColaterais, hasLength(1));
    expect(atualizado.efeitosColaterais.single.nome, 'Tontura');
  });

  test('exclui check-in e cascateia efeitos colaterais', () async {
    final checkin = Checkin(
      id: 'chk-1',
      data: '2026-11-03',
      humor: 4,
      efeitosColaterais: const [
        EfeitoColateral(
          id: 'ef-1',
          checkinId: 'chk-1',
          nome: 'Insônia',
          intensidade: IntensidadeEfeitoColateral.medio,
        ),
      ],
      criadoEm: 1000,
      atualizadoEm: 1000,
    );
    await repository.save(checkin);

    await repository.delete('chk-1');

    expect(await repository.getByData('2026-11-03'), isNull);
    final efeitosNoBanco = await db.query('checkin_efeitos_colaterais');
    expect(efeitosNoBanco, isEmpty);
  });

  test('getPeriodo retorna checkins ordenados por data', () async {
    final chkOntem = Checkin(
      id: 'chk-ontem',
      data: '2026-11-02',
      humor: 2,
      criadoEm: 1000,
      atualizadoEm: 1000,
    );
    final chkHoje = Checkin(
      id: 'chk-hoje',
      data: '2026-11-03',
      humor: 4,
      criadoEm: 2000,
      atualizadoEm: 2000,
    );
    await repository.save(chkHoje);
    await repository.save(chkOntem);

    final lista = await repository.getPeriodo('2026-11-01', '2026-11-04');
    expect(lista, hasLength(2));
    expect(lista[0].data, '2026-11-02');
    expect(lista[1].data, '2026-11-03');
  });
}
