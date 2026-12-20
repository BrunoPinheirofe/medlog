import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../models/alarme_config.dart';
import 'alarme_config_repository.dart';

/// Implementação SQLite de [AlarmeConfigRepository] sobre a linha única `alarme_config`.
class AlarmeConfigRepositorySqflite implements AlarmeConfigRepository {
  const AlarmeConfigRepositorySqflite({Future<Database> Function()? databaseFactory})
      : _databaseFactory = databaseFactory ?? AppDatabase.database;

  final Future<Database> Function() _databaseFactory;

  @override
  Future<AlarmeConfig> carregar() async {
    final db = await _databaseFactory();
    final rows = await db.query('alarme_config', limit: 1);
    final row = rows.isEmpty ? null : rows.first;
    return AlarmeConfig(
      som: (row?['som'] as String?) ?? somAlarmePadrao,
      habilitado: ((row?['habilitado'] as int?) ?? 1) == 1,
      minutosAdiamento: (row?['minutos_adiamento'] as int?) ?? 15,
      vibracaoHabilitada: ((row?['vibracao_habilitada'] as int?) ?? 1) == 1,
      horarioCorteEstimulante:
          (row?['horario_corte_estimulante'] as String?) ?? horarioCorteEstimulantePadrao,
      alertasCriticosHabilitado: ((row?['alertas_criticos_habilitado'] as int?) ?? 0) == 1,
    ).normalizada;
  }

  @override
  Future<void> salvar(AlarmeConfig config) async {
    final db = await _databaseFactory();
    await db.insert(
      'alarme_config',
      {
        'id': 1,
        'som': sonsAlarmeDisponiveis.contains(config.som) ? config.som : somAlarmePadrao,
        'habilitado': config.habilitado ? 1 : 0,
        'minutos_adiamento': config.minutosAdiamento,
        'vibracao_habilitada': config.vibracaoHabilitada ? 1 : 0,
        'horario_corte_estimulante': config.horarioCorteEstimulante,
        'alertas_criticos_habilitado': config.alertasCriticosHabilitado ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
