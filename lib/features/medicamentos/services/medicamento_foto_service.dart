import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Salva fotos de medicamentos (caixa e comprimido) no armazenamento interno
/// do aparelho, mantendo os dados 100% offline.
class MedicamentoFotoService {
  MedicamentoFotoService({
    ImagePicker? picker,
    Future<Directory> Function()? diretorioBaseProvider,
  })  : _picker = picker ?? ImagePicker(),
        _diretorioBaseProvider =
            diretorioBaseProvider ?? getApplicationDocumentsDirectory;

  final ImagePicker _picker;
  final Future<Directory> Function() _diretorioBaseProvider;

  /// Abre câmera ou galeria, copia a imagem para o diretório interno do app
  /// e retorna o caminho local persistente (ou `null` se o usuário cancelar).
  Future<String?> selecionarESalvar({
    required ImageSource source,
    required String tipo,
  }) async {
    final XFile? arquivo = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (arquivo == null) return null;
    return copiarParaDiretorioInterno(arquivo.path, tipo: tipo);
  }

  /// Copia um arquivo existente para `<docs>/medicamentos_fotos/` e retorna o destino.
  Future<String> copiarParaDiretorioInterno(
    String caminhoOrigem, {
    required String tipo,
  }) async {
    final baseDir = await _diretorioBaseProvider();
    final fotosDir = Directory(p.join(baseDir.path, 'medicamentos_fotos'));
    if (!await fotosDir.exists()) {
      await fotosDir.create(recursive: true);
    }

    final extRaw = p.extension(caminhoOrigem).toLowerCase();
    final ext = extRaw.isNotEmpty ? extRaw : '.jpg';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destino = p.join(fotosDir.path, '${tipo}_$timestamp$ext');

    final copiado = await File(caminhoOrigem).copy(destino);
    return copiado.path;
  }

  /// Remove um arquivo local caso ele exista (ignora erros silenciosamente).
  Future<void> removerArquivo(String? caminho) async {
    if (caminho == null || caminho.trim().isEmpty) return;
    try {
      final file = File(caminho);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Falha ao limpar arquivo órfão não deve interromper o fluxo do usuário.
    }
  }
}
