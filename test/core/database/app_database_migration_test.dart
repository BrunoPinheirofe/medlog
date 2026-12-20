import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('migra da versão 1 para a versão 3 preservando medicamentos e adicionando registros_dose e data_inicio',
      () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE medicamentos (
              id TEXT PRIMARY KEY,
              nome TEXT NOT NULL,
              forma TEXT NOT NULL,
              frequencia TEXT NOT NULL,
              dose_valor REAL,
              dose_unidade TEXT,
              cor_hex INTEGER,
              uso_continuo INTEGER NOT NULL DEFAULT 1,
              duracao_dias INTEGER,
              instrucoes TEXT,
              intervalo_horas INTEGER,
              estoque_atual INTEGER NOT NULL DEFAULT 0,
              estoque_minimo INTEGER NOT NULL DEFAULT 5,
              foto_url TEXT,
              criado_em INTEGER NOT NULL,
              atualizado_em INTEGER NOT NULL
            );
          ''');
        },
      ),
    );

    await db.insert('medicamentos', {
      'id': 'med-1',
      'nome': 'Dipirona',
      'forma': 'comprimido',
      'frequencia': 'umaVez',
      'uso_continuo': 1,
      'estoque_atual': 10,
      'estoque_minimo': 5,
      'criado_em': 1000,
      'atualizado_em': 1000,
    });

    await AppDatabase.migrate(db, 1, AppDatabase.databaseVersion);

    final medRows = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-1']);
    expect(medRows, hasLength(1));
    expect(medRows.first['nome'], 'Dipirona');
    expect(medRows.first.containsKey('data_inicio'), isTrue);

    await db.update(
      'medicamentos',
      {'data_inicio': '2026-10-16'},
      where: 'id = ?',
      whereArgs: ['med-1'],
    );
    final atualizado = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-1']);
    expect(atualizado.first['data_inicio'], '2026-10-16');

    await db.insert('registros_dose', {
      'id': '2026-10-16_med-1_08:00',
      'medicamento_id': 'med-1',
      'data': '2026-10-16',
      'horario': '08:00',
      'status': 'pendente',
      'silenciada': 1,
      'extra': 0,
      'registrado_em': 2000,
    });

    final doseRows = await db.query('registros_dose');
    expect(doseRows, hasLength(1));
    expect(doseRows.first['silenciada'], 1);

    await db.close();
  });

  test('migra da versão 3 para a versão 4 convertendo estoque_atual para REAL e adicionando estoque_consumido',
      () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE medicamentos (
              id TEXT PRIMARY KEY,
              nome TEXT NOT NULL,
              forma TEXT NOT NULL,
              frequencia TEXT NOT NULL,
              dose_valor REAL,
              dose_unidade TEXT,
              cor_hex INTEGER,
              uso_continuo INTEGER NOT NULL DEFAULT 1,
              duracao_dias INTEGER,
              data_inicio TEXT,
              instrucoes TEXT,
              intervalo_horas INTEGER,
              estoque_atual INTEGER NOT NULL DEFAULT 0,
              estoque_minimo INTEGER NOT NULL DEFAULT 5,
              foto_url TEXT,
              criado_em INTEGER NOT NULL,
              atualizado_em INTEGER NOT NULL
            );
          ''');
          await db.execute('''
            CREATE TABLE medicamento_horarios (
              medicamento_id TEXT NOT NULL REFERENCES medicamentos(id) ON DELETE CASCADE,
              hora TEXT NOT NULL,
              ordem INTEGER NOT NULL,
              UNIQUE (medicamento_id, hora)
            );
          ''');
          await db.execute('''
            CREATE TABLE registros_dose (
              id TEXT PRIMARY KEY,
              medicamento_id TEXT NOT NULL REFERENCES medicamentos(id) ON DELETE CASCADE,
              data TEXT NOT NULL,
              horario TEXT NOT NULL,
              status TEXT NOT NULL,
              silenciada INTEGER NOT NULL DEFAULT 0,
              extra INTEGER NOT NULL DEFAULT 0,
              registrado_em INTEGER NOT NULL
            );
          ''');
        },
      ),
    );

    await db.insert('medicamentos', {
      'id': 'med-v3',
      'nome': 'Xarope',
      'forma': 'liquido',
      'frequencia': 'duasVezes',
      'dose_valor': 2.5,
      'dose_unidade': 'ml',
      'uso_continuo': 1,
      'data_inicio': '2026-10-15',
      'estoque_atual': 30,
      'estoque_minimo': 5,
      'criado_em': 1000,
      'atualizado_em': 1000,
    });
    await db.insert('medicamento_horarios', {
      'medicamento_id': 'med-v3',
      'hora': '08:00',
      'ordem': 0,
    });
    await db.insert('registros_dose', {
      'id': '2026-10-16_med-v3_08:00',
      'medicamento_id': 'med-v3',
      'data': '2026-10-16',
      'horario': '08:00',
      'status': 'tomada',
      'silenciada': 0,
      'extra': 0,
      'registrado_em': 2000,
    });

    await AppDatabase.migrate(db, 3, 4);

    expect(AppDatabase.databaseVersion, greaterThanOrEqualTo(4));

    final medRows = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v3']);
    expect(medRows, hasLength(1));
    expect((medRows.first['estoque_atual'] as num).toDouble(), 30.0);

    // Aceita atualização fracionária e preserva como REAL
    await db.update(
      'medicamentos',
      {'estoque_atual': 27.5},
      where: 'id = ?',
      whereArgs: ['med-v3'],
    );
    final medAfter = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v3']);
    expect(medAfter.first['estoque_atual'], 27.5);

    // Verifica coluna estoque_consumido nas doses legadas
    final doseRows = await db.query('registros_dose', where: 'id = ?', whereArgs: ['2026-10-16_med-v3_08:00']);
    expect(doseRows, hasLength(1));
    expect(doseRows.first.containsKey('estoque_consumido'), isTrue);
    expect((doseRows.first['estoque_consumido'] as num).toDouble(), 0.0);

    // Verifica que medicamento_horarios continua intacta
    final horarioRows = await db.query('medicamento_horarios', where: 'medicamento_id = ?', whereArgs: ['med-v3']);
    expect(horarioRows, hasLength(1));
    expect(horarioRows.first['hora'], '08:00');

    // Idempotência: chamar migrate(db, 4, 4) não falha nem duplica linhas
    await AppDatabase.migrate(db, 4, 4);
    expect(await db.query('medicamentos'), hasLength(1));

    await db.close();
  });

  test('migra da versão 4 para a versão 5 criando alarme_config com defaults (idempotente)',
      () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE medicamentos (
              id TEXT PRIMARY KEY,
              nome TEXT NOT NULL,
              forma TEXT NOT NULL,
              frequencia TEXT NOT NULL,
              dose_valor REAL,
              dose_unidade TEXT,
              cor_hex INTEGER,
              uso_continuo INTEGER NOT NULL DEFAULT 1,
              duracao_dias INTEGER,
              data_inicio TEXT,
              instrucoes TEXT,
              intervalo_horas INTEGER,
              estoque_atual REAL NOT NULL DEFAULT 0,
              estoque_minimo INTEGER NOT NULL DEFAULT 5,
              foto_url TEXT,
              criado_em INTEGER NOT NULL,
              atualizado_em INTEGER NOT NULL
            );
          ''');
          await db.execute('''
            CREATE TABLE medicamento_horarios (
              medicamento_id TEXT NOT NULL REFERENCES medicamentos(id) ON DELETE CASCADE,
              hora TEXT NOT NULL,
              ordem INTEGER NOT NULL,
              UNIQUE (medicamento_id, hora)
            );
          ''');
          await db.execute('''
            CREATE TABLE registros_dose (
              id TEXT PRIMARY KEY,
              medicamento_id TEXT NOT NULL REFERENCES medicamentos(id) ON DELETE CASCADE,
              data TEXT NOT NULL,
              horario TEXT NOT NULL,
              status TEXT NOT NULL,
              silenciada INTEGER NOT NULL DEFAULT 0,
              extra INTEGER NOT NULL DEFAULT 0,
              estoque_consumido REAL NOT NULL DEFAULT 0,
              registrado_em INTEGER NOT NULL
            );
          ''');
        },
      ),
    );

    await AppDatabase.migrate(db, 4, AppDatabase.databaseVersion);

    final rows = await db.query('alarme_config');
    expect(rows, hasLength(1));
    expect(rows.first['id'], 1);
    expect(rows.first['som'], 'padrao');
    expect(rows.first['habilitado'], 1);

    // Idempotência: migrar de novo não duplica nem perde valores alterados.
    await db.update('alarme_config', {'som': 'sino'}, where: 'id = 1');
    await AppDatabase.migrate(db, 5, AppDatabase.databaseVersion);
    final depois = await db.query('alarme_config');
    expect(depois, hasLength(1));
    expect(depois.first['som'], 'sino');

    await db.close();
  });

  test('migra da versão 5 para a versão 6 criando checkins e checkin_efeitos_colaterais', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE alarme_config (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              som TEXT NOT NULL DEFAULT 'padrao',
              habilitado INTEGER NOT NULL DEFAULT 1
            );
          ''');
          await db.execute(
            "INSERT INTO alarme_config (id, som, habilitado) VALUES (1, 'suave', 0);",
          );
        },
      ),
    );

    await AppDatabase.migrate(db, 5, AppDatabase.databaseVersion);

    // Tabelas criadas
    await db.insert('checkins', {
      'id': 'chk-1',
      'data': '2026-11-03',
      'humor': 4,
      'ansiedade': 2,
      'foco': 3,
      'energia': 4,
      'qualidade_sono': 5,
      'notas': 'Dia produtivo',
      'criado_em': 1730640000000,
      'atualizado_em': 1730640000000,
    });

    await db.insert('checkin_efeitos_colaterais', {
      'id': 'ef-1',
      'checkin_id': 'chk-1',
      'nome': 'Boca seca',
      'intensidade': 'leve',
    });

    final checkinRows = await db.query('checkins', where: 'id = ?', whereArgs: ['chk-1']);
    expect(checkinRows, hasLength(1));
    expect(checkinRows.first['humor'], 4);
    expect(checkinRows.first['notas'], 'Dia produtivo');

    final efeitosRows = await db.query('checkin_efeitos_colaterais', where: 'checkin_id = ?', whereArgs: ['chk-1']);
    expect(efeitosRows, hasLength(1));
    expect(efeitosRows.first['nome'], 'Boca seca');
    expect(efeitosRows.first['intensidade'], 'leve');

    // Validação de chave estrangeira ON DELETE CASCADE
    await db.delete('checkins', where: 'id = ?', whereArgs: ['chk-1']);
    final efeitosAposDelete = await db.query('checkin_efeitos_colaterais', where: 'checkin_id = ?', whereArgs: ['chk-1']);
    expect(efeitosAposDelete, isEmpty);

    // Configuração pré-existente preservada
    final configRows = await db.query('alarme_config');
    expect(configRows.first['som'], 'suave');
    expect(configRows.first['habilitado'], 0);

    // Idempotência
    await AppDatabase.migrate(db, 6, AppDatabase.databaseVersion);
    await db.close();
  });

  test('migra da versão 6 para a versão 7 adicionando minutos_adiamento e vibracao_habilitada na alarme_config', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 6,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE alarme_config (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              som TEXT NOT NULL DEFAULT 'padrao',
              habilitado INTEGER NOT NULL DEFAULT 1
            );
          ''');
          await db.execute(
            "INSERT INTO alarme_config (id, som, habilitado) VALUES (1, 'sino', 1);",
          );
        },
      ),
    );

    await AppDatabase.migrate(db, 6, 7);

    final configRows = await db.query('alarme_config');
    expect(configRows, hasLength(1));
    expect(configRows.first['som'], 'sino');
    expect(configRows.first['habilitado'], 1);
    expect(configRows.first['minutos_adiamento'], 15);
    expect(configRows.first['vibracao_habilitada'], 1);

    await db.close();
  });

  test('migra da versão 7 para a versão 8 adicionando coluna estimulante em medicamentos', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 7,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE medicamentos (
              id TEXT PRIMARY KEY,
              nome TEXT NOT NULL,
              forma TEXT NOT NULL,
              frequencia TEXT NOT NULL,
              dose_valor REAL,
              dose_unidade TEXT,
              cor_hex INTEGER,
              uso_continuo INTEGER NOT NULL DEFAULT 1,
              duracao_dias INTEGER,
              data_inicio TEXT,
              instrucoes TEXT,
              intervalo_horas INTEGER,
              estoque_atual REAL NOT NULL DEFAULT 0,
              estoque_minimo INTEGER NOT NULL DEFAULT 5,
              foto_url TEXT,
              criado_em INTEGER NOT NULL,
              atualizado_em INTEGER NOT NULL
            );
          ''');
          await db.insert('medicamentos', {
            'id': 'med-v7',
            'nome': 'Venvanse',
            'forma': 'capsula',
            'frequencia': 'umaVez',
            'uso_continuo': 1,
            'estoque_atual': 30,
            'estoque_minimo': 5,
            'criado_em': 1000,
            'atualizado_em': 1000,
          });
        },
      ),
    );

    await AppDatabase.migrate(db, 7, 8);

    final rows = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v7']);
    expect(rows, hasLength(1));
    expect(rows.first['nome'], 'Venvanse');
    expect(rows.first['estimulante'], 0);

    // Idempotência: preserva valor atualizado e não falha ao reexecutar.
    await db.update('medicamentos', {'estimulante': 1}, where: 'id = ?', whereArgs: ['med-v7']);
    await AppDatabase.migrate(db, 7, 8);
    final rowsApos = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v7']);
    expect(rowsApos, hasLength(1));
    expect(rowsApos.first['estimulante'], 1);

    await db.close();
  });

  test('migra da versão 8 para a versão 9 adicionando alertas_criticos em alarme_config', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 8,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE alarme_config (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              som TEXT NOT NULL DEFAULT 'padrao',
              habilitado INTEGER NOT NULL DEFAULT 1,
              minutos_adiamento INTEGER NOT NULL DEFAULT 15,
              vibracao_habilitada INTEGER NOT NULL DEFAULT 1
            );
          ''');
          await db.execute(
            "INSERT INTO alarme_config (id, som, habilitado, minutos_adiamento, vibracao_habilitada) VALUES (1, 'suave', 1, 10, 0);",
          );
        },
      ),
    );

    await AppDatabase.migrate(db, 8, 9);

    final rows = await db.query('alarme_config');
    expect(rows, hasLength(1));
    expect(rows.first['som'], 'suave');
    expect(rows.first['minutos_adiamento'], 10);
    expect(rows.first['vibracao_habilitada'], 0);
    expect(rows.first['alertas_criticos'], 0);

    // Idempotência: preserva valor atualizado e não falha ao reexecutar.
    await db.update('alarme_config', {'alertas_criticos': 1}, where: 'id = 1');
    await AppDatabase.migrate(db, 8, 9);
    final rowsApos = await db.query('alarme_config');
    expect(rowsApos, hasLength(1));
    expect(rowsApos.first['alertas_criticos'], 1);

    await db.close();
  });

  test('migra da versão 9 para a versão 10 adicionando foto_comprimido_url em medicamentos', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 9,
        onConfigure: AppDatabase.configureForeignKeys,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE medicamentos (
              id TEXT PRIMARY KEY,
              nome TEXT NOT NULL,
              forma TEXT NOT NULL,
              frequencia TEXT NOT NULL,
              dose_valor REAL,
              dose_unidade TEXT,
              cor_hex INTEGER,
              uso_continuo INTEGER NOT NULL DEFAULT 1,
              duracao_dias INTEGER,
              data_inicio TEXT,
              instrucoes TEXT,
              intervalo_horas INTEGER,
              estoque_atual REAL NOT NULL DEFAULT 0,
              estoque_minimo INTEGER NOT NULL DEFAULT 5,
              foto_url TEXT,
              estimulante INTEGER NOT NULL DEFAULT 0,
              criado_em INTEGER NOT NULL,
              atualizado_em INTEGER NOT NULL
            );
          ''');
          await db.insert('medicamentos', {
            'id': 'med-v9',
            'nome': 'Ritalina',
            'forma': 'comprimido',
            'frequencia': 'duasVezes',
            'uso_continuo': 1,
            'estoque_atual': 20,
            'estoque_minimo': 5,
            'foto_url': '/tmp/caixa.jpg',
            'estimulante': 1,
            'criado_em': 1000,
            'atualizado_em': 1000,
          });
        },
      ),
    );

    await AppDatabase.migrate(db, 9, 10);

    final rows = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v9']);
    expect(rows, hasLength(1));
    expect(rows.first['foto_url'], '/tmp/caixa.jpg');
    expect(rows.first.containsKey('foto_comprimido_url'), isTrue);
    expect(rows.first['foto_comprimido_url'], isNull);

    // Idempotência: preserva valor atualizado e não falha ao reexecutar.
    await db.update(
      'medicamentos',
      {'foto_comprimido_url': '/tmp/comp.jpg'},
      where: 'id = ?',
      whereArgs: ['med-v9'],
    );
    await AppDatabase.migrate(db, 9, 10);
    final rowsApos = await db.query('medicamentos', where: 'id = ?', whereArgs: ['med-v9']);
    expect(rowsApos, hasLength(1));
    expect(rowsApos.first['foto_comprimido_url'], '/tmp/comp.jpg');

    await db.close();
  });
}

