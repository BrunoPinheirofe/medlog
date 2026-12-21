import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mascote_coruja.dart';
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

  Future<void> _tentarMudarData(
    BuildContext context,
    CheckinState state,
    DateTime novaData,
  ) async {
    final bloc = context.read<CheckinBloc>();
    if (state.houveAlteracoes) {
      final descartar = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Descartar alterações?'),
          content: const Text(
            'Você fez alterações neste check-in que ainda não foram salvas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Continuar editando'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Descartar e mudar data'),
            ),
          ],
        ),
      );
      if (descartar != true || !context.mounted) return;
    }
    bloc.add(MudarDataCheckin(novaData));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;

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
                    if (MascoteController.habilitado.value)
                      const MascoteCoruja(
                        tamanho: 32,
                        humor: HumorMascote.happy,
                        animar: false,
                        permitirToque: false,
                      )
                    else
                      Icon(Icons.check_circle_outline, color: colors.sucessoTexto),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.mensagemSucesso!,
                        style: TextStyle(color: colors.sucessoTexto),
                      ),
                    ),
                  ],
                ),
                backgroundColor: colors.sucessoFundo,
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

        final jaSalvoSemAlteracoes =
            !state.houveAlteracoes && state.checkin.criadoEm > 0;
        final isSalvando = state.status == CheckinStatus.salvando;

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
                          _BarraSeletorData(
                            data: state.dataSelecionada,
                            onMudarData: (nova) => _tentarMudarData(context, state, nova),
                          ),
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
                        child: jaSalvoSemAlteracoes
                            ? OutlinedButton.icon(
                                key: const Key('btn_salvar_checkin'),
                                onPressed: null,
                                icon: Icon(
                                  Icons.check_circle,
                                  color: colors.sucessoTexto,
                                ),
                                label: Text(
                                  'Check-in salvo',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: colors.sucessoTexto,
                                  ),
                                ),
                              )
                            : FilledButton.icon(
                                key: const Key('btn_salvar_checkin'),
                                onPressed: isSalvando
                                    ? null
                                    : () {
                                        context.read<CheckinBloc>().add(const SalvarCheckin());
                                      },
                                icon: isSalvando
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: theme.colorScheme.onPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.check_circle_outline),
                                label: Text(
                                  isSalvando ? 'Salvando...' : 'Salvar check-in',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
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
  const _BarraSeletorData({
    required this.data,
    required this.onMudarData,
  });

  final DateTime data;
  final ValueChanged<DateTime> onMudarData;

  DateTime get _hoje {
    final agora = DateTime.now();
    return DateTime(agora.year, agora.month, agora.day);
  }

  bool _isHoje(DateTime d) {
    final h = _hoje;
    return d.year == h.year && d.month == h.month && d.day == h.day;
  }

  String _formatarDataExtenso(DateTime d) {
    const meses = [
      'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
      'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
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
    final hoje = _hoje;

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            IconButton(
              key: const Key('btn_data_anterior'),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Dia anterior',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () {
                final anterior = data.subtract(const Duration(days: 1));
                onMudarData(anterior);
              },
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final dataInicialSegura = data.isAfter(hoje) ? hoje : data;
                  final selecionada = await showDatePicker(
                    context: context,
                    initialDate: dataInicialSegura,
                    firstDate: DateTime(2020),
                    lastDate: hoje,
                  );
                  if (selecionada != null && context.mounted) {
                    onMudarData(selecionada);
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
                          Flexible(
                            child: Text(
                              _formatarDataExtenso(data),
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (eHoje) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Hoje',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 12,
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
              tooltip: eHoje ? 'Você já está em hoje' : 'Próximo dia',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: eHoje
                  ? null
                  : () {
                      final proxima = data.add(const Duration(days: 1));
                      if (!proxima.isAfter(hoje)) {
                        onMudarData(proxima);
                      }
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.speed, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Como você está se sentindo?',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Rápido e sem obrigação de preencher tudo.',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 24),
            _FileiraMetrica(
              titulo: 'Humor',
              ancoraEsquerda: 'Baixo',
              ancoraDireita: 'Ótimo',
              icone: Icons.mood,
              niveis: MetricasCheckin.humor,
              selecionado: state.checkin.humor,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarHumor(v)),
              prefixoKey: 'humor',
            ),
            const SizedBox(height: 18),
            _FileiraMetrica(
              titulo: 'Ansiedade',
              ancoraEsquerda: 'Calma (1)',
              ancoraDireita: 'Intensa (5)',
              escalaInvertida: true,
              icone: Icons.psychology_outlined,
              niveis: MetricasCheckin.ansiedade,
              selecionado: state.checkin.ansiedade,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarAnsiedade(v)),
              prefixoKey: 'ansiedade',
            ),
            const SizedBox(height: 18),
            _FileiraMetrica(
              titulo: 'Foco',
              ancoraEsquerda: 'Disperso',
              ancoraDireita: 'Focado',
              icone: Icons.center_focus_strong_outlined,
              niveis: MetricasCheckin.foco,
              selecionado: state.checkin.foco,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarFoco(v)),
              prefixoKey: 'foco',
            ),
            const SizedBox(height: 18),
            _FileiraMetrica(
              titulo: 'Energia',
              ancoraEsquerda: 'Baixa',
              ancoraDireita: 'Alta',
              icone: Icons.bolt,
              niveis: MetricasCheckin.energia,
              selecionado: state.checkin.energia,
              onSelecionar: (v) => context.read<CheckinBloc>().add(AlterarEnergia(v)),
              prefixoKey: 'energia',
            ),
            const SizedBox(height: 18),
            _FileiraMetrica(
              titulo: 'Qualidade do sono',
              ancoraEsquerda: 'Ruim',
              ancoraDireita: 'Ótima',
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
    required this.ancoraEsquerda,
    required this.ancoraDireita,
    required this.icone,
    required this.niveis,
    required this.selecionado,
    required this.onSelecionar,
    required this.prefixoKey,
    this.escalaInvertida = false,
  });

  final String titulo;
  final String ancoraEsquerda;
  final String ancoraDireita;
  final IconData icone;
  final List<NivelMetrica> niveis;
  final int? selecionado;
  final ValueChanged<int> onSelecionar;
  final String prefixoKey;
  final bool escalaInvertida;

  (Color fundo, Color texto, Color borda) _coresAtivas(
    BuildContext context,
    int valor,
  ) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    if (!escalaInvertida) {
      return (
        theme.colorScheme.primaryContainer,
        theme.colorScheme.onPrimaryContainer,
        theme.colorScheme.primary,
      );
    }
    if (valor <= 2) {
      return (colors.sucessoFundo, colors.sucessoTexto, colors.sucessoTexto);
    }
    if (valor == 3) {
      return (colors.atencaoFundo, colors.atencaoTexto, colors.atencaoBorda);
    }
    return (colors.perigoFundo, colors.perigoTexto, colors.perigoBorda);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;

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
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            if (escalaInvertida) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.atencaoFundo,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Menor = melhor',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.atencaoTexto,
                  ),
                ),
              ),
            ] else if (selecionado != null) ...[
              const SizedBox(width: 8),
              Text(
                '(${niveis.firstWhere((n) => n.valor == selecionado).label})',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '← $ancoraEsquerda',
              style: theme.textTheme.labelMedium?.copyWith(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              '$ancoraDireita →',
              style: theme.textTheme.labelMedium?.copyWith(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: niveis.map((nivel) {
            final isAtivo = selecionado == nivel.valor;
            final cores = _coresAtivas(context, nivel.valor);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Semantics(
                  button: true,
                  selected: isAtivo,
                  label: '$titulo: ${nivel.label}',
                  child: InkWell(
                    key: Key('btn_${prefixoKey}_${nivel.valor}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelecionar(nivel.valor),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      constraints: const BoxConstraints(minHeight: 62),
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                      decoration: BoxDecoration(
                        color: isAtivo
                            ? cores.$1
                            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isAtivo
                              ? cores.$3
                              : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                          width: isAtivo ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            nivel.emoji,
                            style: TextStyle(fontSize: isAtivo ? 22 : 19),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            nivel.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 12,
                              fontWeight: isAtivo ? FontWeight.bold : FontWeight.w500,
                              color: isAtivo
                                  ? cores.$2
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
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
                  'Efeitos colaterais',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Sentiu algum desconforto hoje? Toque para escolher e definir a intensidade.',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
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
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              ...efeitosAtivos.map((efeito) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                efeito.nome,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              tooltip: 'Remover ${efeito.nome}',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () =>
                                  bloc.add(RemoverEfeitoColateral(efeito.nome)),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: SegmentedButton<IntensidadeEfeitoColateral>(
                            key: Key('seg_intensidade_${efeito.nome}'),
                            segments: [
                              ButtonSegment(
                                value: IntensidadeEfeitoColateral.leve,
                                label: Text(
                                  'Leve',
                                  key: Key('btn_intensidade_${efeito.nome}_leve'),
                                ),
                              ),
                              ButtonSegment(
                                value: IntensidadeEfeitoColateral.medio,
                                label: Text(
                                  'Médio',
                                  key: Key('btn_intensidade_${efeito.nome}_medio'),
                                ),
                              ),
                              ButtonSegment(
                                value: IntensidadeEfeitoColateral.forte,
                                label: Text(
                                  'Forte',
                                  key: Key('btn_intensidade_${efeito.nome}_forte'),
                                ),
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
                          ),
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
        title: const Text('Adicionar sintoma'),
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
                  'Anotação do dia (opcional)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Algum acontecimento ou detalhe que queira lembrar na consulta?',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('input_notas_checkin'),
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Escreva aqui livremente...',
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
