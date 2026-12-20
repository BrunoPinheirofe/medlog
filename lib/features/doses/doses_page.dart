import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/alarme_scheduler.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/modais_seguranca.dart';
import '../alarme/repositories/alarme_config_repository.dart';
import '../medicamentos/domain/estoque_dose_calculator.dart';
import '../medicamentos/domain/schedule_calculator.dart';
import '../medicamentos/models/medicamento.dart';
import '../medicamentos/repositories/medicamento_repository.dart';
import '../medicamentos/views/detalhe_medicamento_page.dart';
import 'bloc/doses_bloc.dart';
import 'models/registro_dose.dart';
import 'repositories/dose_repository.dart';

class DosesPage extends StatelessWidget {
  const DosesPage({
    super.key,
    this.medicamentoRepository,
    this.doseRepository,
    this.alarmeConfigRepository,
    this.alarmeScheduler,
    this.dataInicial,
    this.medicamentoIdDestaque,
    this.agoraProvider,
  });

  final MedicamentoRepository? medicamentoRepository;
  final DoseRepository? doseRepository;
  final AlarmeConfigRepository? alarmeConfigRepository;
  final AlarmeScheduler? alarmeScheduler;
  final DateTime? dataInicial;
  final String? medicamentoIdDestaque;

  /// Injetável para testes determinísticos de horário de corte de estimulantes.
  final TimeOfDay Function()? agoraProvider;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DosesBloc(
        medicamentoRepository: medicamentoRepository,
        doseRepository: doseRepository,
        alarmeConfigRepository: alarmeConfigRepository,
        alarmeScheduler: alarmeScheduler ?? AlarmeScheduler.instance,
        dataInicial: dataInicial,
      )..add(const LoadDosesDia()),
      child: _DosesView(
        medicamentoRepository: medicamentoRepository,
        medicamentoIdDestaque: medicamentoIdDestaque,
        agoraProvider: agoraProvider ?? TimeOfDay.now,
      ),
    );
  }
}

class _DosesView extends StatefulWidget {
  const _DosesView({
    this.medicamentoRepository,
    this.medicamentoIdDestaque,
    required this.agoraProvider,
  });

  final MedicamentoRepository? medicamentoRepository;
  final String? medicamentoIdDestaque;
  final TimeOfDay Function() agoraProvider;

  @override
  State<_DosesView> createState() => _DosesViewState();
}

class _DosesViewState extends State<_DosesView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.medicamentoIdDestaque != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool _isHoje(DateTime d) {
    final agora = DateTime.now();
    return d.year == agora.year && d.month == agora.month && d.day == agora.day;
  }

  Future<void> _registrarDoseComSeguranca(
    BuildContext context,
    ItemDoseDia item,
    DosesState state, {
    bool isReRegistro = false,
  }) async {
    final bloc = context.read<DosesBloc>();
    if (item.isTomada || isReRegistro) {
      final horaRef = item.registradoEm != null
          ? formatarTimestampHora(item.registradoEm!)
          : ScheduleCalculator.formatar(item.horario);
      final confirmado = await confirmarDoseDupla(
        context,
        nomeMedicamento: item.medicamento.nome,
        horarioRegistrado: horaRef,
      );
      if (!confirmado || !context.mounted) return;
      bloc.add(RegistrarDoseExtraEvent(item.medicamento, horario: widget.agoraProvider()));
      return;
    }

    final agora = widget.agoraProvider();
    if (item.medicamento.estimulante &&
        horarioAposCorte(agora, state.horarioCorteEstimulante)) {
      final confirmado = await confirmarEstimulanteNoite(
        context,
        nomeMedicamento: item.medicamento.nome,
        horarioCorte: state.horarioCorteEstimulante,
        horarioAtual: formatarHoraMinuto(agora),
      );
      if (!confirmado || !context.mounted) return;
    }

    bloc.add(AlterarStatusDose(item, StatusDose.tomada));
  }

  Future<void> _confirmarGrupoHorario(
    BuildContext context,
    GrupoHorarioDoses grupo,
    DosesState state,
  ) async {
    final bloc = context.read<DosesBloc>();
    final todasTomadas = grupo.todasTomadas;
    final horarioTexto = ScheduleCalculator.formatar(grupo.horario);

    if (todasTomadas) {
      final desmarcar = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text('Desmarcar doses das $horarioTexto?'),
          content: Text(
            'Todas as ${grupo.itens.length} doses deste horário serão marcadas como pendentes novamente.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Desmarcar'),
            ),
          ],
        ),
      );
      if (desmarcar == true && context.mounted) {
        bloc.add(MarcarGrupoHorarioTomado(grupo));
      }
      return;
    }

    final pendentes = grupo.itens.where((i) => !i.isTomada).toList();
    final agora = widget.agoraProvider();
    final temEstimulanteTarde = pendentes.any(
      (i) =>
          i.medicamento.estimulante &&
          horarioAposCorte(agora, state.horarioCorteEstimulante),
    );
    if (temEstimulanteTarde) {
      final nomes = pendentes
          .where((i) => i.medicamento.estimulante)
          .map((i) => i.medicamento.nome)
          .join(', ');
      final ok = await confirmarEstimulanteNoite(
        context,
        nomeMedicamento: nomes,
        horarioCorte: state.horarioCorteEstimulante,
        horarioAtual: formatarHoraMinuto(agora),
      );
      if (!ok || !context.mounted) return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Marcar todas às $horarioTexto?'),
        content: Text(
          pendentes.length == 1
              ? 'Confirmar ${pendentes.first.medicamento.nome} como tomada?'
              : 'Confirmar ${pendentes.length} doses deste horário como tomadas?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmado == true && context.mounted) {
      bloc.add(MarcarGrupoHorarioTomado(grupo));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DosesBloc, DosesState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        final ehHoje = _isHoje(state.dataSelecionada);

        return Column(
          children: [
            _CalendarioSemanalStrip(
              dataSelecionada: state.dataSelecionada,
              ehHoje: ehHoje,
              onSelectData: (data) {
                context.read<DosesBloc>().add(SelectDataDoses(data));
              },
              onVoltarHoje: () {
                context.read<DosesBloc>().add(SelectDataDoses(DateTime.now()));
              },
            ),
            Expanded(
              child: state.status == DosesStatus.loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      controller: _scrollController,
                      children: [
                        if (!ehHoje)
                          _AvisoOutroDia(
                            data: state.dataSelecionada,
                            onVoltarHoje: () {
                              context
                                  .read<DosesBloc>()
                                  .add(SelectDataDoses(DateTime.now()));
                            },
                          ),
                        for (final alerta in state.alertasEstoque)
                          _BannerEstoqueBaixo(
                            key: ValueKey(
                              'banner_estoque_baixo_${alerta.medicamento.id}',
                            ),
                            alerta: alerta,
                            medicamentoRepository: widget.medicamentoRepository,
                          ),
                        if (state.semDosesAgendadas)
                          const _EstadoSemDosesCard()
                        else
                          for (final grupo in state.gruposHorario)
                            _CardGrupoHorario(
                              grupo: grupo,
                              state: state,
                              medicamentoRepository: widget.medicamentoRepository,
                              onMarcarTodas: () =>
                                  _confirmarGrupoHorario(context, grupo, state),
                              onTomei: (item) =>
                                  _registrarDoseComSeguranca(context, item, state),
                              onRegistrarNovamente: (item) =>
                                  _registrarDoseComSeguranca(
                                    context,
                                    item,
                                    state,
                                    isReRegistro: true,
                                  ),
                            ),
                        const SizedBox(height: 12),
                        _SecaoDoseExtra(
                          dosesExtras: state.dosesExtras,
                          gruposHorario: state.gruposHorario,
                          medicamentosDisponiveis: state.medicamentosDisponiveis,
                          horarioCorteEstimulante: state.horarioCorteEstimulante,
                          agoraProvider: widget.agoraProvider,
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _AvisoOutroDia extends StatelessWidget {
  const _AvisoOutroDia({required this.data, required this.onVoltarHoje});

  final DateTime data;
  final VoidCallback onVoltarHoje;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = data.day.toString().padLeft(2, '0');
    final m = data.month.toString().padLeft(2, '0');
    final diaSemana = switch (data.weekday) {
      DateTime.monday => 'segunda',
      DateTime.tuesday => 'terça',
      DateTime.wednesday => 'quarta',
      DateTime.thursday => 'quinta',
      DateTime.friday => 'sexta',
      DateTime.saturday => 'sábado',
      _ => 'domingo',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 16,
            color: theme.colorScheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Vendo $diaSemana, $d/$m',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: onVoltarHoje,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Voltar para hoje'),
          ),
        ],
      ),
    );
  }
}

class _BannerEstoqueBaixo extends StatelessWidget {
  const _BannerEstoqueBaixo({
    super.key,
    required this.alerta,
    this.medicamentoRepository,
  });

  final AlertaEstoqueBaixo alerta;
  final MedicamentoRepository? medicamentoRepository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: colors.atencaoFundo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.atencaoBorda),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final bloc = context.read<DosesBloc>();
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => DetalheMedicamentoPage(
                medicamento: alerta.medicamento,
                repository: medicamentoRepository,
              ),
            ),
          );
          if (context.mounted) {
            bloc.add(const LoadDosesDia());
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: colors.atencaoTexto,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alerta.medicamento.nome,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.atencaoTexto,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      alerta.mensagem,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.atencaoTexto,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarioSemanalStrip extends StatelessWidget {
  const _CalendarioSemanalStrip({
    required this.dataSelecionada,
    required this.ehHoje,
    required this.onSelectData,
    required this.onVoltarHoje,
  });

  final DateTime dataSelecionada;
  final bool ehHoje;
  final ValueChanged<DateTime> onSelectData;
  final VoidCallback onVoltarHoje;

  static const List<String> _siglasDias = [
    'DOM',
    'SEG',
    'TER',
    'QUA',
    'QUI',
    'SEX',
    'SÁB',
  ];

  static const List<String> _meses = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];

  List<DateTime> _diasDaSemana(DateTime base) {
    final offsetDomingo = base.weekday % 7;
    final domingo = DateTime(base.year, base.month, base.day - offsetDomingo);
    return List.generate(
      7,
      (i) => DateTime(domingo.year, domingo.month, domingo.day + i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final dias = _diasDaSemana(dataSelecionada);
    final tituloMes = '${_meses[dataSelecionada.month - 1]} ${dataSelecionada.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              children: [
                Text(
                  tituloMes,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (ehHoje)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Hoje',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  )
                else
                  TextButton(
                    onPressed: onVoltarHoje,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('Ir para hoje'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(7, (index) {
              final dia = dias[index];
              final selecionado =
                  dia.year == dataSelecionada.year &&
                  dia.month == dataSelecionada.month &&
                  dia.day == dataSelecionada.day;
              final eDiaAtual =
                  dia.year == agora.year &&
                  dia.month == agora.month &&
                  dia.day == agora.day;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selecionado,
                  label: '${_siglasDias[index]} dia ${dia.day}',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onSelectData(dia),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      constraints: const BoxConstraints(minHeight: 56),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: selecionado
                            ? theme.colorScheme.primary
                            : eDiaAtual
                                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _siglasDias[index],
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selecionado
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${dia.day}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: selecionado || eDiaAtual
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: selecionado
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _CardGrupoHorario extends StatelessWidget {
  const _CardGrupoHorario({
    required this.grupo,
    required this.state,
    required this.onMarcarTodas,
    required this.onTomei,
    required this.onRegistrarNovamente,
    this.medicamentoRepository,
  });

  final GrupoHorarioDoses grupo;
  final DosesState state;
  final VoidCallback onMarcarTodas;
  final ValueChanged<ItemDoseDia> onTomei;
  final ValueChanged<ItemDoseDia> onRegistrarNovamente;
  final MedicamentoRepository? medicamentoRepository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    final horarioTexto = ScheduleCalculator.formatar(grupo.horario);
    final todasTomadas = grupo.todasTomadas;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    horarioTexto,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Spacer(),
                  if (grupo.itens.length > 1)
                    Semantics(
                      button: true,
                      label: todasTomadas
                          ? 'Desmarcar todas as doses das $horarioTexto'
                          : 'Marcar todas as doses das $horarioTexto',
                      child: TextButton.icon(
                        key: Key('btn_marcar_todas_$horarioTexto'),
                        onPressed: onMarcarTodas,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: todasTomadas
                              ? colors.sucessoTexto
                              : theme.colorScheme.primary,
                          backgroundColor: todasTomadas
                              ? colors.sucessoFundo
                              : theme.colorScheme.primaryContainer
                                  .withValues(alpha: 0.45),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: Icon(
                          todasTomadas ? Icons.done_all : Icons.check,
                          size: 18,
                        ),
                        label: Text(todasTomadas ? 'Todas feitas' : 'Marcar todas'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
            for (var i = 0; i < grupo.itens.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 72,
                  endIndent: 16,
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
              _LinhaMedicamentoDose(
                item: grupo.itens[i],
                medicamentoRepository: medicamentoRepository,
                onTomei: () => onTomei(grupo.itens[i]),
                onRegistrarNovamente: () => onRegistrarNovamente(grupo.itens[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinhaMedicamentoDose extends StatelessWidget {
  const _LinhaMedicamentoDose({
    required this.item,
    required this.onTomei,
    required this.onRegistrarNovamente,
    this.medicamentoRepository,
  });

  final ItemDoseDia item;
  final VoidCallback onTomei;
  final VoidCallback onRegistrarNovamente;
  final MedicamentoRepository? medicamentoRepository;

  void _abrirResumoDose(BuildContext context) {
    final bloc = context.read<DosesBloc>();
    final med = item.medicamento;
    final theme = Theme.of(context);
    final colors = context.medLogColors;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final cor = med.corHex != null
            ? Color(med.corHex!)
            : theme.colorScheme.primary;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: cor.withValues(alpha: 0.16),
                      foregroundColor: cor,
                      child: Icon(med.forma.icon, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            med.nome,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            [
                              if (med.descricaoDose.isNotEmpty) med.descricaoDose,
                              med.forma.label,
                            ].join(' • '),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (med.estimulante)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.atencaoFundo,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: colors.atencaoBorda),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt, size: 16, color: colors.atencaoTexto),
                        const SizedBox(width: 6),
                        Text(
                          'Medicamento estimulante',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.atencaoTexto,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (med.instrucoes != null && med.instrucoes!.trim().isNotEmpty) ...[
                  Text(
                    'Instruções',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(med.instrucoes!, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                ],
                Text(
                  item.isTomada
                      ? 'Tomada às ${item.registradoEm != null ? formatarTimestampHora(item.registradoEm!) : ScheduleCalculator.formatar(item.horario)}'
                      : item.isPulada
                          ? 'Pulada — sem problemas.'
                          : 'Prevista para ${ScheduleCalculator.formatar(item.horario)}.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: item.isTomada
                        ? colors.sucessoTexto
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () async {
                          Navigator.of(sheetContext).pop();
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DetalheMedicamentoPage(
                                medicamento: med,
                                repository: medicamentoRepository,
                              ),
                            ),
                          );
                          if (context.mounted) {
                            bloc.add(const LoadDosesDia());
                          }
                        },
                        child: const Text('Ver detalhes'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          if (item.isTomada) {
                            onRegistrarNovamente();
                          } else {
                            onTomei();
                          }
                        },
                        child: Text(item.isTomada ? 'Registrar outra' : 'Tomei'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    final med = item.medicamento;
    final cor = med.corHex != null
        ? Color(med.corHex!)
        : theme.colorScheme.primary;

    final subtituloPartes = [
      med.descricaoDose.isNotEmpty ? med.descricaoDose : med.forma.label,
      if (med.instrucoes != null && med.instrucoes!.trim().isNotEmpty)
        med.instrucoes!.trim(),
      if (item.silenciada && !item.isTomada) 'Alarme silenciado',
    ];

    final Color bgColor;
    if (item.isTomada) {
      bgColor = colors.sucessoFundo.withValues(alpha: 0.45);
    } else if (item.isPulada) {
      bgColor = colors.neutroFundo.withValues(alpha: 0.65);
    } else {
      bgColor = Colors.transparent;
    }

    return ColoredBox(
      color: bgColor,
      child: InkWell(
        key: Key('card_dose_${med.id}_${ScheduleCalculator.formatar(item.horario)}'),
        onTap: () => _abrirResumoDose(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: item.isTomada
                          ? colors.sucessoFundo
                          : item.isPulada
                              ? colors.neutroFundo
                              : cor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      item.isTomada
                          ? Icons.check_circle
                          : item.isPulada
                              ? Icons.pause_circle_outline
                              : med.forma.icon,
                      color: item.isTomada
                          ? colors.sucessoTexto
                          : item.isPulada
                              ? colors.neutroTexto
                              : cor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                med.nome,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: item.isTomada || item.isPulada
                                      ? theme.colorScheme.onSurfaceVariant
                                      : theme.colorScheme.onSurface,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (med.estimulante && !item.isTomada) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.atencaoFundo,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Estimulante',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 12,
                                    color: colors.atencaoTexto,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtituloPartes.join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    key: Key(
                      'menu_dose_${med.id}_${ScheduleCalculator.formatar(item.horario)}',
                    ),
                    icon: const Icon(Icons.more_horiz),
                    tooltip: 'Opções da dose',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onSelected: (acao) async {
                      final bloc = context.read<DosesBloc>();
                      switch (acao) {
                        case 'registrar_novamente':
                          onRegistrarNovamente();
                        case 'desmarcar':
                          bloc.add(AlterarStatusDose(item, StatusDose.pendente));
                        case 'pular':
                          bloc.add(
                            AlterarStatusDose(
                              item,
                              item.isPulada ? StatusDose.pendente : StatusDose.pulada,
                            ),
                          );
                        case 'silenciar':
                          bloc.add(ToggleSilenciarDose(item));
                        case 'detalhes':
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DetalheMedicamentoPage(
                                medicamento: med,
                                repository: medicamentoRepository,
                              ),
                            ),
                          );
                          if (context.mounted) {
                            bloc.add(const LoadDosesDia());
                          }
                      }
                    },
                    itemBuilder: (context) => [
                      if (item.isTomada) ...[
                        const PopupMenuItem(
                          value: 'registrar_novamente',
                          child: Text('Registrar novamente'),
                        ),
                        const PopupMenuItem(
                          value: 'desmarcar',
                          child: Text('Desfazer registro'),
                        ),
                      ] else ...[
                        PopupMenuItem(
                          value: 'pular',
                          child: Text(item.isPulada ? 'Reabrir dose' : 'Pular dose'),
                        ),
                        PopupMenuItem(
                          value: 'silenciar',
                          child: Text(
                            item.silenciada
                                ? 'Ativar alarme da dose'
                                : 'Silenciar esta dose',
                          ),
                        ),
                      ],
                      const PopupMenuItem(
                        value: 'detalhes',
                        child: Text('Ver medicamento'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (item.isTomada)
                Row(
                  children: [
                    Icon(Icons.check_circle, size: 16, color: colors.sucessoTexto),
                    const SizedBox(width: 6),
                    Text(
                      item.registradoEm != null
                          ? 'Tomada às ${formatarTimestampHora(item.registradoEm!)}'
                          : 'Tomada',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        color: colors.sucessoTexto,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              else if (item.isPulada)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pulada — sem problemas',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          color: colors.neutroTexto,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: onTomei,
                      child: const Text('Tomei agora'),
                    ),
                  ],
                )
              else
                SizedBox(
                  height: 48,
                  child: Semantics(
                    button: true,
                    label:
                        'Marcar ${med.nome} ${med.descricaoDose} como tomada',
                    child: FilledButton.icon(
                      key: Key(
                        'btn_tomei_${med.id}_${ScheduleCalculator.formatar(item.horario)}',
                      ),
                      onPressed: onTomei,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Tomei'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecaoDoseExtra extends StatelessWidget {
  const _SecaoDoseExtra({
    required this.dosesExtras,
    required this.gruposHorario,
    required this.medicamentosDisponiveis,
    required this.horarioCorteEstimulante,
    required this.agoraProvider,
  });

  final List<ItemDoseDia> dosesExtras;
  final List<GrupoHorarioDoses> gruposHorario;
  final List<Medicamento> medicamentosDisponiveis;
  final String horarioCorteEstimulante;
  final TimeOfDay Function() agoraProvider;

  int? _ultimoHorarioTomadoHoje(String medicamentoId) {
    int? ultimo;
    for (final grupo in gruposHorario) {
      for (final item in grupo.itens) {
        if (item.medicamento.id == medicamentoId && item.isTomada) {
          final ts = item.registradoEm;
          if (ts != null && (ultimo == null || ts > ultimo)) {
            ultimo = ts;
          }
        }
      }
    }
    for (final extra in dosesExtras) {
      if (extra.medicamento.id == medicamentoId && extra.isTomada) {
        final ts = extra.registradoEm;
        if (ts != null && (ultimo == null || ts > ultimo)) {
          ultimo = ts;
        }
      }
    }
    return ultimo;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Precisou de uma dose extra?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        for (final extra in dosesExtras)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colors.sucessoFundo,
                foregroundColor: colors.sucessoTexto,
                child: Icon(extra.medicamento.forma.icon),
              ),
              title: Text(
                extra.medicamento.nome,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Dose extra registrada às ${ScheduleCalculator.formatar(extra.horario)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Remover dose extra',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () {
                  if (extra.registroId != null) {
                    context.read<DosesBloc>().add(
                      RemoverDoseExtraEvent(
                        extra.registroId!,
                        extra.medicamento.id,
                      ),
                    );
                  }
                },
              ),
            ),
          ),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            key: const Key('btn_registrar_dose_extra'),
            onPressed: () => _abrirSeletorDoseExtra(context),
            icon: const Icon(Icons.add),
            label: const Text('Registrar dose extra'),
          ),
        ),
      ],
    );
  }

  void _abrirSeletorDoseExtra(BuildContext context) {
    final bloc = context.read<DosesBloc>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        if (medicamentosDisponiveis.isEmpty) {
          return const SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nenhum medicamento cadastrado para registrar dose extra.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final sos = medicamentosDisponiveis
            .where((m) => m.frequencia == Frequencia.quandoNecessario)
            .toList();
        final outros = medicamentosDisponiveis
            .where((m) => m.frequencia != Frequencia.quandoNecessario)
            .toList();

        Widget buildItem(Medicamento med, {required bool isSos}) {
          final cor = med.corHex != null
              ? Color(med.corHex!)
              : theme.colorScheme.primary;
          return ListTile(
            leading: Icon(med.forma.icon, color: cor),
            title: Text(med.nome),
            subtitle: Text(
              isSos ? 'Quando necessário (SOS)' : med.frequencia.label,
            ),
            trailing: const Icon(Icons.add_circle_outline),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final ultimoTs = _ultimoHorarioTomadoHoje(med.id);
              if (ultimoTs != null) {
                final ok = await confirmarDoseDupla(
                  context,
                  nomeMedicamento: med.nome,
                  horarioRegistrado: formatarTimestampHora(ultimoTs),
                );
                if (!ok || !context.mounted) return;
              } else if (!isSos) {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dialogCtx) => AlertDialog(
                    title: Text('Registrar dose extra de ${med.nome}?'),
                    content: const Text(
                      'Este remédio tem uso diário agendado. Confirme se deseja registrar uma dose adicional agora.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(true),
                        child: const Text('Confirmar'),
                      ),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
              }

              final agora = agoraProvider();
              if (med.estimulante &&
                  horarioAposCorte(agora, horarioCorteEstimulante)) {
                final ok = await confirmarEstimulanteNoite(
                  context,
                  nomeMedicamento: med.nome,
                  horarioCorte: horarioCorteEstimulante,
                  horarioAtual: formatarHoraMinuto(agora),
                );
                if (!ok || !context.mounted) return;
              }

              bloc.add(RegistrarDoseExtraEvent(med, horario: agora));
            },
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  child: Text(
                    'Registrar dose extra',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Divider(),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      if (sos.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                          child: Text(
                            'Quando necessário (SOS)',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        for (final med in sos) buildItem(med, isSos: true),
                      ],
                      if (outros.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                          child: Text(
                            'Outros medicamentos',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        for (final med in outros) buildItem(med, isSos: false),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EstadoSemDosesCard extends StatelessWidget {
  const _EstadoSemDosesCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.event_note_outlined,
              size: 44,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Nenhuma dose agendada para este dia',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Cadastre um remédio na aba Remédios ou registre uma dose extra abaixo.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
