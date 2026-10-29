import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/core/database/app_database.dart';
import 'package:medlog/features/alarme/models/alarme_config.dart';
import 'package:medlog/features/alarme/repositories/alarme_config_repository_sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Future<Database> Function() factory;

  setUp(() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: AppDatabase.databaseVersion,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) => AppDatabase.createSchema(db),
      ),
    );
    factory = () => Future.value(db);
  });

  test('carregar retorna defaults padrao/ligado em banco novo', () async {
    final repo = AlarmeConfigRepositorySqflite(databaseFactory: factory);
    final config = await repo.carregar();
    expect(config.som, 'padrao');
    expect(config.habilitado, isTrue);
  });

  test('salvar persiste som e estado ligado/desligado', () async {
    final repo = AlarmeConfigRepositorySqflite(databaseFactory: factory);

    await repo.salvar(const AlarmeConfig(som: 'sino', habilitado: false));
    final desligado = await repo.carregar();
    expect(desligado.som, 'sino');
    expect(desligado.habilitado, isFalse);

    await repo.salvar(const AlarmeConfig(som: 'suave', habilitado: true));
    final ligado = await repo.carregar();
    expect(ligado.som, 'suave');
    expect(ligado.habilitado, isTrue);
  });

  test('salvar/carregar normalizam som desconhecido para o padrão', () async {
    final repo = AlarmeConfigRepositorySqflite(databaseFactory: factory);
    await repo.salvar(const AlarmeConfig(som: 'desconhecido', habilitado: true));
    final config = await repo.carregar();
    expect(config.som, somAlarmePadrao);
  });
}
