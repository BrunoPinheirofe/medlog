import '../models/checkin.dart';

abstract class CheckinRepository {
  Future<Checkin?> getByData(String dataIso);
  Future<List<Checkin>> getPeriodo(String dataInicioIso, String dataFimIso);
  Future<void> save(Checkin checkin);
  Future<void> delete(String id);
}
