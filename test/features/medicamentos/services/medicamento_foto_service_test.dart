import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medlog/features/medicamentos/services/medicamento_foto_service.dart';
import 'package:path/path.dart' as p;

void main() {
  test('copia foto para diretório interno do app e remove arquivo existente', () async {
    final tempRoot = await Directory.systemTemp.createTemp('medlog_foto_test_');
    addTearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    final origem = File(p.join(tempRoot.path, 'origem.jpg'));
    await origem.writeAsBytes([1, 2, 3, 4]);

    final docsDir = Directory(p.join(tempRoot.path, 'docs'));
    await docsDir.create();

    final service = MedicamentoFotoService(
      diretorioBaseProvider: () async => docsDir,
    );

    final destino = await service.copiarParaDiretorioInterno(
      origem.path,
      tipo: 'caixa',
    );

    expect(p.isWithin(docsDir.path, destino), isTrue);
    expect(await File(destino).exists(), isTrue);
    expect(await File(destino).readAsBytes(), [1, 2, 3, 4]);

    await service.removerArquivo(destino);
    expect(await File(destino).exists(), isFalse);
  });
}
