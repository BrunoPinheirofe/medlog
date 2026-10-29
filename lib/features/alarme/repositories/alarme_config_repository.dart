import '../../alarme/models/alarme_config.dart';

/// Persistência das configurações do alarme de medicamentos.
abstract class AlarmeConfigRepository {
  /// Carrega a configuração atual; se inexistente, retorna os defaults.
  Future<AlarmeConfig> carregar();

  /// Salva a configuração (liga/desliga som, som selecionado).
  Future<void> salvar(AlarmeConfig config);
}
