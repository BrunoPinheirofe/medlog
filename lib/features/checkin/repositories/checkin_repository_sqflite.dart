import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../models/checkin.dart';
import '../models/efeito_colateral.dart';
import 'checkin_repository.dart';

typedef DatabaseProvider = Future<Database> Function();

class CheckinRepositorySqflite implements CheckinRepository {
  CheckinRepositorySqflite({DatabaseProvider? databaseProvider})
      : _dbProvider = databaseProvider ?? AppDatabase.database;

  final DatabaseProvider _dbProvider;

  @override
  Future<Checkin?> getByData(String dataIso) async {
    final db = await _dbProvider();
    final rows = await db.query(
      'checkins',
      where: 'data = ?',
      whereArgs: [dataIso],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    final checkinRow = rows.first;
    final checkinId = checkinRow['id']! as String;

    final efeitosRows = await db.query(
      'checkin_efeitos_colaterais',
      where: 'checkin_id = ?',
      whereArgs: [checkinId],
    );

    final efeitos = efeitosRows.map((r) => EfeitoColateral.fromMap(r)).toList();
    return Checkin.fromRow(checkinRow, efeitos: efeitos);
  }

  @override
  Future<List<Checkin>> getPeriodo(String dataInicioIso, String dataFimIso) async {
    final db = await _dbProvider();
    final rows = await db.query(
      'checkins',
      where: 'data >= ? AND data <= ?',
      whereArgs: [dataInicioIso, dataFimIso],
      orderBy: 'data ASC',
    );

    final resultado = <Checkin>[];
    for (final row in rows) {
      final checkinId = row['id']! as String;
      final efeitosRows = await db.query(
        'checkin_efeitos_colaterais',
        where: 'checkin_id = ?',
        whereArgs: [checkinId],
      );
      final efeitos = efeitosRows.map((r) => EfeitoColateral.fromMap(r)).toList();
      resultado.add(Checkin.fromRow(row, efeitos: efeitos));
    }

    return resultado;
  }

  @override
  Future<void> save(Checkin checkin) async {
    final db = await _dbProvider();
    await db.transaction((txn) async {
      await txn.insert(
        'checkins',
        checkin.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'checkin_efeitos_colaterais',
        where: 'checkin_id = ?',
        whereArgs: [checkin.id],
      );

      for (final efeito in checkin.efeitosColaterais) {
        await txn.insert(
          'checkin_efeitos_colaterais',
          efeito.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> delete(String id) async {
    final db = await _dbProvider();
    await db.delete(
      'checkins',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
