import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'bloc/checkin_bloc.dart';
import 'bloc/checkin_event.dart';
import 'bloc/checkin_state.dart';
import 'models/efeito_colateral.dart';
import 'models/metricas_checkin.dart';
import 'repositories/checkin_repository.dart';

class CheckinPage extends StatelessWidget {
  const CheckinPage({
    super.key,
    this.repository,
    this.dataInicial,
  });

  final CheckinRepository? repository;
  final DateTime? dataInicial;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CheckinBloc(
        repository: repository,
        dataInicial: dataInicial,
      )..add(CarregarCheckin(dataInicial ?? DateTime.now())),
      child: const _CheckinView(),
    );
  }
}

class _CheckinView extends StatefulWidget {
  const _CheckinView();

  @override
  State<_CheckinView> createState() => _CheckinViewState();
}

class _CheckinViewState extends State<_CheckinView> {
  final TextEditingController _notasController = TextEditingController();
  String? _ultimaDataIso;

  @override
  void dispose() {
    _notasController.dispose();
    super.dispose();
  }

  void _sincronizarNotas(CheckinState state) {
    final dataIso = state.checkin.data;
    if (_ultimaDataIso != dataIso) {
      _ultimaDataIso = dataIso;
      final textoAtual = state.checkin.notas ?? '';
      if (_notasController.text != textoAtual) {
        _notasController.text = textoAtual;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<CheckinBloc, CheckinState>(
      listener: (context, state) {
        _sincronizarNotas(state);

        if (state.status == CheckinStatus.salvoSucesso && state.mensagemSucesso != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.mensagemSucesso!)),
                  ],
                ),
                backgroundColor: Colors.green.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
        } else if (state.status == CheckinStatus.falha && state.mensagemErro != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.mensagemErro!),
                backgroundColor: theme.colorScheme.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
      },
      builder: (context, state) {
        _sincronizarNotas(state);

        return state.status == CheckinStatus.carregando && state.checkin.criadoEm == 0
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        context.read<CheckinBloc>().add(CarregarCheckin(state.dataSelecionada));
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          _BarraSeletorData(data: state.dataSelecionada),
                          const SizedBox(height: 12),
                          _CardMedidoresVisuais(state: state),
                          const SizedBox(height: 16),
                          _CardEfeitosColaterais(state: state),
                          const SizedBox(height: 16),
                          _CardObservacoes(controller: _notasController),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      border: Border(
                        top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.15)),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          key: const Key('btn_salvar_checkin'),
                          onPressed: state.status == CheckinStatus.salvando
                              ? null
                              : () {
                                  context.read<CheckinBloc>().add(const SalvarCheckin());
                                },
                          icon: state.status == CheckinStatus.salvando
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(
                            state.status == CheckinStatus.salvando
                                ? 'Salvando...'
                                : (state.houveAlteracoes ? 'Salvar Alterações' : 'Salvar Check-in'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
      },
    );
  }
}

class _BarraSeletorData extends StatelessWidget {
  const _BarraSeletorData({required this.data});

  final DateTime data;

  bool _isHoje(DateTime d) {
    final agora = DateTime.now();
    return d.year == agora.year && d.month == agora.month && d.day == agora.day;
  }

  String _formatarDataExtenso(DateTime d) {
    const meses = [
      'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
      'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'
    ];
    final diaSemana = switch (d.weekday) {
      DateTime.monday => 'Seg',
      DateTime.tuesday => 'Ter',
      DateTime.wednesday => 'Qua',
      DateTime.thursday => 'Qui',
      DateTime.friday => 'Sex',
      DateTime.saturday => 'Sáb',
      _ => 'Dom',
    };
    return '$diaSemana, ${d.day} de ${meses[d.month - 1]} de ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final eHoje = _isHoje(data);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            IconButton(
              key: const Key('btn_data_anterior'),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Dia anterior',
              onPressed: () {
                final anterior = data.subtract(const Duration(days: 1));
                context.read<CheckinBloc>().add(MudarDataCheckin(anterior));
              },
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final selecionada = await showDatePicker(
                    context: context,
                    initialDate: data,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (selecionada != null && context.mounted) {
                    context.read<CheckinBloc>().add(MudarDataCheckin(selecionada));
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatarDataExtenso(data),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (eHoje) ...[
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Hoje',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('btn_data_proxima'),
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Próximo dia',
              onPressed: () {
                final proxima = data.add(const Duration(days: 1));
                context.read<CheckinBloc>().add(MudarDataCheckin(proxima));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CardMedidoresVisuais extends StatelessWidget {
  const _CardMedidoresVisuais({required this.state});

  final CheckinState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.speed, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Como você está se sentindo?',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Avaliação em 1 toque (< 10 segundos). Sem pressão para preencher tudo.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
            const Divider(height: 24),
            _FileiraMetrica(
              titulo: 'Humor',
              icone: Icons.mood,
              niveis: MetricasCheckin.humor,
              selecionado: state.checkin.humor,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarHumor(v)),
              prefixoKey: 'humor',
            ),
            const SizedBox(height: 16),
            _FileiraMetrica(
              titulo: 'Ansiedade',
              icone: Icons.psychology_outlined,
              niveis: MetricasCheckin.ansiedade,
              selecionado: state.checkin.ansiedade,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarAnsiedade(v)),
              prefixoKey: 'ansiedade',
            ),
            const SizedBox(height: 16),
            _FileiraMetrica(
              titulo: 'Foco',
              icone: Icons.center_focus_strong_outlined,
              niveis: MetricasCheckin.foco,
              selecionado: state.checkin.foco,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarFoco(v)),
              prefixoKey: 'foco',
            ),
            const SizedBox(height: 16),
            _FileiraMetrica(
              titulo: 'Energia',
              icone: Icons.bolt,
              niveis: MetricasCheckin.energia,
              selecionado: state.checkin.energia,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarEnergia(v)),
              prefixoKey: 'energia',
            ),
            const SizedBox(height: 16),
            _FileiraMetrica(
              titulo: 'Qualidade do Sono',
              icone: Icons.bedtime_outlined,
              niveis: MetricasCheckin.sono,
              selecionado: state.checkin.qualidadeSono,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarQualidadeSono(v)),
              prefixoKey: 'sono',
            ),
          ],
        ),
      ),
    );
  }
}

class _FileiraMetrica extends StatelessWidget {
  const _FileiraMetrica({
    required this.titulo,
    required this.icone,
    required this.niveis,
    required this.selecionado,
    required this.onSelecionar,
    required this.prefixoKey,
  });

  final String titulo;
  final IconData icone;
  final List<NivelMetrica> niveis;
  final int? selecionado;
  final ValueChanged<int> onSelecionar;
  final String prefixoKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              titulo,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (selecionado != null) ...[
              const SizedBox(width: 8),
              Text(
                '(${niveis.firstWhere((n) => n.valor == selecionado).label})',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: niveis.map((nivel) {
            final isAtivo = selecionado == nivel.valor;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  key: Key('btn_${prefixoKey}_${nivel.valor}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelecionar(nivel.valor),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isAtivo
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isAtivo
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                        width: isAtivo ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          nivel.emoji,
                          style: TextStyle(fontSize: isAtivo ? 22 : 18),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          nivel.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: isAtivo ? FontWeight.bold : FontWeight.normal,
                            color: isAtivo
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.textTheme.bodySmall?.color,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _CardEfeitosColaterais extends StatelessWidget {
  const _CardEfeitosColaterais({required this.state});

  final CheckinState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<CheckinBloc>();
    final efeitosAtivos = state.checkin.efeitosColaterais;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.healing_outlined, color: theme.colorScheme.error),
                const SizedBox(width: 8),
                Text(
                  'Efeitos Colaterais',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Sentiu algum desconforto hoje? Toque para escolher e definir a intensidade.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...MetricasCheckin.efeitosColateraisComuns.map((nome) {
                  final ativo = efeitosAtivos.any(
                    (e) => e.nome.toLowerCase() == nome.toLowerCase(),
                  );
                  return FilterChip(
                    key: Key('chip_efeito_$nome'),
                    label: Text(nome),
                    selected: ativo,
                    onSelected: (selected) {
                      if (selected) {
                        bloc.add(AlternarEfeitoColateral(
                          nome: nome,
                          intensidade: IntensidadeEfeitoColateral.leve,
                        ));
                      } else {
                        bloc.add(RemoverEfeitoColateral(nome));
                      }
                    },
                  );
                }),
                ActionChip(
                  key: const Key('btn_adicionar_outro_sintoma'),
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Outro sintoma'),
                  onPressed: () => _mostrarDialogoOutroSintoma(context),
                ),
              ],
            ),
            if (efeitosAtivos.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Intensidade dos sintomas sentidos:',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              ...efeitosAtivos.map((efeito) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            efeito.nome,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SegmentedButton<IntensidadeEfeitoColateral>(
                          key: Key('seg_intensidade_${efeito.nome}'),
                          segments: [
                            ButtonSegment(
                              value: IntensidadeEfeitoColateral.leve,
                              label: Text('Leve', key: Key('btn_intensidade_${efeito.nome}_leve')),
                            ),
                            ButtonSegment(
                              value: IntensidadeEfeitoColateral.medio,
                              label: Text('Médio', key: Key('btn_intensidade_${efeito.nome}_medio')),
                            ),
                            ButtonSegment(
                              value: IntensidadeEfeitoColateral.forte,
                              label: Text('Forte', key: Key('btn_intensidade_${efeito.nome}_forte')),
                            ),
                          ],
                          selected: {efeito.intensidade},
                          onSelectionChanged: (selecao) {
                            if (selecao.isNotEmpty) {
                              bloc.add(AlternarEfeitoColateral(
                                nome: efeito.nome,
                                intensidade: selecao.first,
                              ));
                            }
                          },
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: 'Remover ${efeito.nome}',
                          onPressed: () => bloc.add(RemoverEfeitoColateral(efeito.nome)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  void _mostrarDialogoOutroSintoma(BuildContext context) {
    final textController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Adicionar Sintoma'),
        content: TextField(
          controller: textController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nome do sintoma (ex: Tremores)',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final nome = textController.text.trim();
              if (nome.isNotEmpty) {
                context.read<CheckinBloc>().add(AlternarEfeitoColateral(
                  nome: nome,
                  intensidade: IntensidadeEfeitoColateral.leve,
                ));
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
  }
}

class _CardObservacoes extends StatelessWidget {
  const _CardObservacoes({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notes_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Anotações do Dia (opcional)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Algum acontecimento, gatilho ou detalhe relevante?',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('input_notas_checkin'),
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Escreva aqui livremente...',
                hintStyle: theme.textTheme.bodySmall,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (texto) {
                context.read<CheckinBloc>().add(AlterarNotas(texto));
              },
            ),
          ],
        ),
      ),
    );
  }
}
