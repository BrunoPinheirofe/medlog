import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medlog/features/medicamentos/bloc/cadastro_medicamento_bloc.dart';
import 'package:medlog/features/medicamentos/models/medicamento.dart';
import 'package:medlog/features/medicamentos/services/medicamento_foto_service.dart';

import '../repositories/fake_repository.dart';

class _FakeFotoService extends MedicamentoFotoService {
  final List<String> removidos = [];

  @override
  Future<void> removerArquivo(String? caminho) async {
    if (caminho != null && caminho.isNotEmpty) {
      removidos.add(caminho);
    }
  }
}

void main() {
  test('remove fotos substituídas ou apagadas apenas após SaveMedicamento confirmado', () async {
    final repo = FakeMedicamentoRepository();
    final fotoService = _FakeFotoService();
    const inicial = Medicamento(
      id: 'med-foto-1',
      nome: 'Sertralina',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      fotoUrl: '/docs/caixa_antiga.jpg',
      fotoComprimidoUrl: '/docs/comp_antigo.jpg',
    );
    repo.store[inicial.id] = inicial;

    final bloc = CadastroMedicamentoBloc(
      repository: repo,
      fotoService: fotoService,
      medicamentoInicial: inicial,
    );

    // Substitui foto da caixa e remove foto do comprimido.
    bloc.add(const UpdateFoto('/docs/caixa_nova.jpg'));
    bloc.add(const UpdateFotoComprimido(null));
    await Future<void>.delayed(Duration.zero);

    // Antes de salvar, nenhum arquivo é removido (seguro para cancelamento).
    expect(fotoService.removidos, isEmpty);

    bloc.add(SaveMedicamento());
    await bloc.stream.firstWhere((s) => s.isSuccess);

    expect(fotoService.removidos, containsAll(['/docs/caixa_antiga.jpg', '/docs/comp_antigo.jpg']));
    expect(fotoService.removidos, isNot(contains('/docs/caixa_nova.jpg')));
    await bloc.close();
  });

  test('não remove nenhuma foto se SaveMedicamento falhar', () async {
    final repo = FakeMedicamentoRepository()..erroAoSalvar = Exception('erro disco');
    final fotoService = _FakeFotoService();
    const inicial = Medicamento(
      id: 'med-foto-erro',
      nome: 'Sertralina',
      forma: FormaMedicamento.comprimido,
      frequencia: Frequencia.umaVez,
      horarios: [TimeOfDay(hour: 8, minute: 0)],
      fotoUrl: '/docs/caixa_antiga.jpg',
      fotoComprimidoUrl: '/docs/comp_antigo.jpg',
    );
    repo.store[inicial.id] = inicial;

    final bloc = CadastroMedicamentoBloc(
      repository: repo,
      fotoService: fotoService,
      medicamentoInicial: inicial,
    );

    bloc.add(const UpdateFoto('/docs/caixa_nova.jpg'));
    bloc.add(const UpdateFotoComprimido(null));
    bloc.add(SaveMedicamento());
    await bloc.stream.firstWhere((s) => s.errorMessage != null);

    expect(fotoService.removidos, isEmpty);
    await bloc.close();
  });
}
