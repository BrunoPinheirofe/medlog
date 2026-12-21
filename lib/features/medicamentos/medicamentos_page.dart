import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/mascote_coruja.dart';

import '../../core/services/alarme_scheduler.dart';
import '../../core/theme/app_theme.dart';
import 'bloc/medicamentos_bloc.dart';
import 'domain/estoque_dose_calculator.dart';
import 'models/medicamento.dart';
import 'repositories/medicamento_repository.dart';
import 'views/cadastro_medicamento_page.dart';
import 'views/detalhe_medicamento_page.dart';

/// Listagem de medicamentos persistidos no SQLite local, via [MedicamentosBloc].
class MedicamentosPage extends StatelessWidget {
  const MedicamentosPage({
    super.key,
    this.repository,
    this.onCadastrarPrimeiro,
  });

  /// Injetável para testes; em produção usa a implementação SQLite.
  final MedicamentoRepository? repository;

  /// Callback opcional para o botão do estado vazio.
  final VoidCallback? onCadastrarPrimeiro;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MedicamentosBloc(
        repository: repository,
        alarmeScheduler: AlarmeScheduler.instance,
      )..add(LoadMedicamentos()),
      child: _MedicamentosView(
        repository: repository,
        onCadastrarPrimeiro: onCadastrarPrimeiro,
      ),
    );
  }
}

class _MedicamentosView extends StatelessWidget {
  const _MedicamentosView({
    this.repository,
    this.onCadastrarPrimeiro,
  });

  final MedicamentoRepository? repository;
  final VoidCallback? onCadastrarPrimeiro;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MedicamentosBloc, MedicamentosState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        if (state.status == MedicamentosStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.estaVazia) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: MascoteController.habilitado,
                    builder: (context, habilitado, _) {
                      if (!habilitado) {
                        return Icon(
                          Icons.medication_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        );
                      }
                      return const MascoteCoruja(
                        key: Key('mascote_vazio_medicamentos'),
                        tamanho: 112,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhum remédio cadastrado ainda.',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tudo fica salvo só neste celular.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onCadastrarPrimeiro ??
                        () async {
                          final bloc = context.read<MedicamentosBloc>();
                          final salvo = await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CadastroMedicamentoPage(
                                repository: repository,
                              ),
                            ),
                          );
                          if (salvo != null && context.mounted) {
                            bloc.add(LoadMedicamentos());
                          }
                        },
                    icon: const Icon(Icons.add),
                    label: const Text('Cadastrar primeiro remédio'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: state.medicamentos.length,
          itemBuilder: (context, index) {
            final medicamento = state.medicamentos[index];
            return _MedicamentoCard(
              medicamento: medicamento,
              onTap: () => _abrirDetalhes(context, medicamento),
            );
          },
        );
      },
    );
  }

  Future<void> _abrirDetalhes(BuildContext context, Medicamento medicamento) async {
    final Medicamento? excluido = await Navigator.of(context).push<Medicamento>(
      MaterialPageRoute(
        builder: (_) => DetalheMedicamentoPage(
          medicamento: medicamento,
          repository: repository,
        ),
      ),
    );
    if (!context.mounted) return;
    if (excluido != null) {
      _executarExclusaoComDesfazer(context, excluido);
    } else {
      context.read<MedicamentosBloc>().add(LoadMedicamentos());
    }
  }

  void _executarExclusaoComDesfazer(BuildContext context, Medicamento medicamento) {
    final bloc = context.read<MedicamentosBloc>();
    bloc.add(DeleteMedicamento(medicamento.id));

    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('${medicamento.nome} foi removido'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () => bloc.add(RestoreMedicamento(medicamento)),
        ),
      ),
    );
    final timer = Timer(const Duration(seconds: 5), controller.close);
    controller.closed.whenComplete(timer.cancel);
  }
}

class _MedicamentoCard extends StatelessWidget {
  const _MedicamentoCard({
    required this.medicamento,
    required this.onTap,
  });

  final Medicamento medicamento;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    final bool estoqueBaixo = medicamento.estoqueAtual <= medicamento.estoqueMinimo;
    final String detalhes = [
      if (medicamento.doseValor != null && medicamento.doseValor! > 0)
        medicamento.descricaoDose,
      medicamento.forma.label,
      medicamento.frequencia.label,
    ].join(' • ');

    final Color cor = medicamento.corHex != null
        ? Color(medicamento.corHex!)
        : theme.colorScheme.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: cor.withValues(alpha: 0.14),
                foregroundColor: cor,
                child: Icon(medicamento.forma.icon),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicamento.nome,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalhes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (medicamento.estimulante || estoqueBaixo) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (medicamento.estimulante)
                            _BadgeInfo(
                              label: 'Estimulante',
                              icone: Icons.bolt,
                              fundo: colors.atencaoFundo,
                              texto: colors.atencaoTexto,
                            ),
                          if (estoqueBaixo)
                            _BadgeInfo(
                              label:
                                  'Restam ${formatarEstoque(medicamento.estoqueAtual)} un.',
                              icone: Icons.inventory_2_outlined,
                              fundo: colors.atencaoFundo,
                              texto: colors.atencaoTexto,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeInfo extends StatelessWidget {
  const _BadgeInfo({
    required this.label,
    required this.icone,
    required this.fundo,
    required this.texto,
  });

  final String label;
  final IconData icone;
  final Color fundo;
  final Color texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 14, color: texto),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: texto,
            ),
          ),
        ],
      ),
    );
  }
}
