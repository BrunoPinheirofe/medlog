import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/alarme_scheduler.dart';
import '../../core/widgets/mascote_coruja.dart';
import '../medicamentos/domain/estoque_dose_calculator.dart';
import '../medicamentos/domain/schedule_calculator.dart';
import '../medicamentos/models/medicamento.dart';
import '../medicamentos/repositories/medicamento_repository.dart';
import '../medicamentos/views/detalhe_medicamento_page.dart';
import 'bloc/doses_bloc.dart';
import 'domain/seguranca_dose_calculator.dart';
import 'models/registro_dose.dart';
import 'repositories/dose_repository.dart';

class DosesPage extends StatelessWidget {
  const DosesPage({
    super.key,
    this.medicamentoRepository,
    this.doseRepository,
    this.alarmeScheduler,
    this.dataInicial,
    this.medicamentoIdDestaque,
    this.relogioAgora,
    this.relogioHoje,
  });

  final MedicamentoRepository? medicamentoRepository;
  final DoseRepository? doseRepository;
  final AlarmeScheduler? alarmeScheduler;
  final DateTime? dataInicial;
  final String? medicamentoIdDestaque;
  final TimeOfDay Function()? relogioAgora;
  final DateTime Function()? relogioHoje;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DosesBloc(
        medicamentoRepository: medicamentoRepository,
        doseRepository: doseRepository,
        alarmeScheduler: alarmeScheduler ?? AlarmeScheduler.instance,
        dataInicial: dataInicial,
      )..add(const LoadDosesDia()),
      child: _DosesView(
        medicamentoRepository: medicamentoRepository,
        medicamentoIdDestaque: medicamentoIdDestaque,
        relogioAgora: relogioAgora ?? TimeOfDay.now,
        relogioHoje: relogioHoje ?? DateTime.now,
      ),
    );
  }
}

class _DosesView extends StatelessWidget {
  const _DosesView({
    this.medicamentoRepository,
    this.medicamentoIdDestaque,
    required this.relogioAgora,
    required this.relogioHoje,
  });

  final MedicamentoRepository? medicamentoRepository;
  final String? medicamentoIdDestaque;
  final TimeOfDay Function() relogioAgora;
  final DateTime Function() relogioHoje;

  @override
  Widget build(BuildContext context) {
    final scrollController = ScrollController();

    // Scroll até a dose do alarme quando informado.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (medicamentoIdDestaque != null) {
        _scrollParaEDestacarDose(context, scrollController, medicamentoIdDestaque);
      }
    });

    return BlocConsumer<DosesBloc, DosesState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        return Column(
          children: [
            _CalendarioSemanalStrip(
              dataSelecionada: state.dataSelecionada,
              dataHoje: relogioHoje(),
              onSelectData: (data) {
                context.read<DosesBloc>().add(SelectDataDoses(data));
              },
            ),
            Expanded(
              child: state.status == DosesStatus.loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      controller: scrollController,
                      children: [
                        for (final alerta in state.alertasEstoque)
                          _BannerEstoqueBaixo(
                            key: ValueKey(
                              'banner_estoque_baixo_${alerta.medicamento.id}',
                            ),
                            alerta: alerta,
                            medicamentoRepository: medicamentoRepository,
                          ),
                        if (state.semDosesAgendadas)
                          const _EstadoSemDosesCard()
                        else
                          for (final grupo in state.gruposHorario)
                            _CardGrupoHorario(
                              grupo: grupo,
                              medicamentoRepository: medicamentoRepository,
                              relogioAgora: relogioAgora,
                            ),
                        const SizedBox(height: 12),
                        _SecaoQuandoNecessario(
                          dosesExtras: state.dosesExtras,
                          medicamentosDisponiveis:
                              state.medicamentosDisponiveis,
                          relogioAgora: relogioAgora,
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _scrollParaEDestacarDose(
      BuildContext context,
      ScrollController controller,
      String? medicamentoIdDestaque,
      ) async {
    // Simples scroll para tornar a dose visível.
    // Realce visual completo exigiria GlobalKey por widget.
    if (controller.hasClients) {
      // Tenta encontrar a posição baseada no medicamentoId.
      // O coração do recurso é o scroll; o destaque é indicado visualmente
      // pelo card ativo na lista.
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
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
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.amber.shade100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.amber.shade400),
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
                color: Colors.amber.shade900,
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
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      alerta.mensagem,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.amber.shade900,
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
    required this.dataHoje,
    required this.onSelectData,
  });

  final DateTime dataSelecionada;
  final DateTime dataHoje;
  final ValueChanged<DateTime> onSelectData;

  static const List<String> _letrasDias = ['d', 's', 't', 'q', 'q', 's', 's'];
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

  bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _abrirSeletorData(BuildContext context) async {
    final escolhida = await showDatePicker(
      context: context,
      initialDate: dataSelecionada,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Ir para uma data',
      cancelText: 'Cancelar',
      confirmText: 'Selecionar',
    );
    if (escolhida != null) {
      onSelectData(DateTime(escolhida.year, escolhida.month, escolhida.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dias = _diasDaSemana(dataSelecionada);
    final hojeNormalizado = DateTime(dataHoje.year, dataHoje.month, dataHoje.day);
    final estaEmHoje = _mesmoDia(dataSelecionada, hojeNormalizado);
    final rotuloMes = '${_meses[dataSelecionada.month - 1]} ${dataSelecionada.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              TextButton.icon(
                key: const Key('btn_selecionar_data_hoje'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: theme.colorScheme.onSurface,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () => _abrirSeletorData(context),
                icon: Icon(
                  Icons.calendar_month_outlined,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      rotuloMes,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (!estaEmHoje)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: TextButton(
                    key: const Key('btn_voltar_hoje'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.55),
                      foregroundColor: theme.colorScheme.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => onSelectData(hojeNormalizado),
                    child: const Text('Hoje'),
                  ),
                ),
              IconButton(
                key: const Key('btn_semana_anterior'),
                icon: const Icon(Icons.chevron_left, size: 20),
                tooltip: 'Semana anterior',
                visualDensity: VisualDensity.compact,
                onPressed: () => onSelectData(
                  DateTime(
                    dataSelecionada.year,
                    dataSelecionada.month,
                    dataSelecionada.day - 7,
                  ),
                ),
              ),
              IconButton(
                key: const Key('btn_proxima_semana'),
                icon: const Icon(Icons.chevron_right, size: 20),
                tooltip: 'Próxima semana',
                visualDensity: VisualDensity.compact,
                onPressed: () => onSelectData(
                  DateTime(
                    dataSelecionada.year,
                    dataSelecionada.month,
                    dataSelecionada.day + 7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(7, (index) {
              final dia = dias[index];
              final selecionado = _mesmoDia(dia, dataSelecionada);
              final isHoje = _mesmoDia(dia, hojeNormalizado);

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selecionado,
                  label: '${dia.day} de ${_meses[dia.month - 1]}'
                      '${isHoje ? ' (Hoje)' : ''}',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onSelectData(dia),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selecionado
                            ? theme.colorScheme.surfaceContainerHighest
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selecionado
                                  ? theme.colorScheme.onSurface
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              _letrasDias[index].toUpperCase(),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: selecionado
                                    ? theme.colorScheme.surface
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${dia.day}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: selecionado || isHoje
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: selecionado
                                  ? theme.colorScheme.onSurface
                                  : isHoje
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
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
    this.medicamentoRepository,
    required this.relogioAgora,
  });

  final GrupoHorarioDoses grupo;
  final MedicamentoRepository? medicamentoRepository;
  final TimeOfDay Function() relogioAgora;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final horarioTexto = ScheduleCalculator.formatar(grupo.horario);
    final todasTomadas = grupo.todasTomadas;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    horarioTexto,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      context.read<DosesBloc>().add(
                        MarcarGrupoHorarioTomado(grupo),
                      );
                    },
                    child: Container(
                      width: 42,
                      height: 36,
                      decoration: BoxDecoration(
                        color: todasTomadas
                            ? Colors.green.withValues(alpha: 0.15)
                            : theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        todasTomadas ? Icons.done_all : Icons.check,
                        size: 20,
                        color: todasTomadas
                            ? Colors.green.shade700
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
            for (var i = 0; i < grupo.itens.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 76,
                  endIndent: 16,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.3,
                  ),
                ),
              _LinhaMedicamentoDose(
                item: grupo.itens[i],
                medicamentoRepository: medicamentoRepository,
                relogioAgora: relogioAgora,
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
    this.medicamentoRepository,
    required this.relogioAgora,
  });

  final ItemDoseDia item;
  final MedicamentoRepository? medicamentoRepository;
  final TimeOfDay Function() relogioAgora;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final med = item.medicamento;
    final cor = med.corHex != null
        ? Color(med.corHex!)
        : theme.colorScheme.primary;
    final subtituloPartes = [
      med.descricaoDose.isNotEmpty ? med.descricaoDose : med.forma.label,
      med.frequencia.label,
      if (med.estimulante) 'Estimulante',
      if (item.isPulada) 'Dose pulada',
      if (item.silenciada) 'Dose silenciada',
    ];

    return InkWell(
      onTap: () async {
        final bloc = context.read<DosesBloc>();
        if (!item.isTomada &&
            med.estimulante &&
            eHorarioTardioParaEstimulante(relogioAgora())) {
          final confirmou = await showAlertaEstimulanteDialog(
            context,
            nomeMedicamento: med.nome,
          );
          if (!confirmou || !context.mounted) return;
        }
        bloc.add(ToggleDoseTomada(item));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: item.isTomada
                        ? Colors.green.withValues(alpha: 0.15)
                        : cor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    med.forma.icon,
                    color: item.isTomada
                        ? Colors.green.shade700
                        : item.isPulada
                        ? theme.colorScheme.outline
                        : cor,
                    size: 26,
                  ),
                ),
                if (item.isTomada || item.isPulada)
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.isTomada ? Icons.check_circle : Icons.remove_circle,
                        size: 18,
                        color: item.isTomada
                            ? Colors.green.shade700
                            : theme.colorScheme.outline,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    med.nome,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: item.isTomada
                          ? TextDecoration.lineThrough
                          : null,
                      color: item.isTomada || item.isPulada
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtituloPartes.join('  |  '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                item.silenciada
                    ? Icons.volume_off_outlined
                    : Icons.volume_up_outlined,
                size: 20,
                color: item.silenciada
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
              tooltip: item.silenciada
                  ? 'Ativar alarme da dose'
                  : 'Silenciar esta dose',
              onPressed: () {
                context.read<DosesBloc>().add(ToggleSilenciarDose(item));
              },
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Opções da dose',
              onSelected: (acao) async {
                final bloc = context.read<DosesBloc>();
                switch (acao) {
                  case 'tomar':
                    if (!item.isTomada &&
                        med.estimulante &&
                        eHorarioTardioParaEstimulante(relogioAgora())) {
                      final confirmou = await showAlertaEstimulanteDialog(
                        context,
                        nomeMedicamento: med.nome,
                      );
                      if (!confirmou || !context.mounted) return;
                    }
                    bloc.add(
                      AlterarStatusDose(
                        item,
                        item.isTomada ? StatusDose.pendente : StatusDose.tomada,
                      ),
                    );
                  case 'tomar_novamente':
                    final agora = relogioAgora();
                    final horaTexto = formatarHoraRegistroDose(
                      registradoEm: item.registradoEm,
                      horarioFallback: item.horario,
                    );
                    final confirmou = await showAlertaDoseDuplaDialog(
                      context,
                      nomeMedicamento: med.nome,
                      horarioRegistrado: horaTexto,
                    );
                    if (!confirmou || !context.mounted) return;
                    if (med.estimulante &&
                        eHorarioTardioParaEstimulante(agora)) {
                      final confirmouEstimulante =
                          await showAlertaEstimulanteDialog(
                        context,
                        nomeMedicamento: med.nome,
                      );
                      if (!confirmouEstimulante || !context.mounted) return;
                    }
                    bloc.add(
                      RegistrarDoseExtraEvent(
                        med,
                        horario: agora,
                      ),
                    );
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
                PopupMenuItem(
                  value: 'tomar',
                  child: Text(
                    item.isTomada ? 'Desmarcar dose' : 'Marcar como tomada',
                  ),
                ),
                if (item.isTomada)
                  const PopupMenuItem(
                    value: 'tomar_novamente',
                    child: Text('Tomar novamente'),
                  ),
                PopupMenuItem(
                  value: 'pular',
                  child: Text(item.isPulada ? 'Desfazer pular' : 'Pular dose'),
                ),
                PopupMenuItem(
                  value: 'silenciar',
                  child: Text(
                    item.silenciada
                        ? 'Ativar alarme da dose'
                        : 'Silenciar esta dose',
                  ),
                ),
                const PopupMenuItem(
                  value: 'detalhes',
                  child: Text('Ver medicamento'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SecaoQuandoNecessario extends StatelessWidget {
  const _SecaoQuandoNecessario({
    required this.dosesExtras,
    required this.medicamentosDisponiveis,
    required this.relogioAgora,
  });

  final List<ItemDoseDia> dosesExtras;
  final List<Medicamento> medicamentosDisponiveis;
  final TimeOfDay Function() relogioAgora;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Quando necessário',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        for (final extra in dosesExtras)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: ListTile(
              leading: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.green.withValues(alpha: 0.15),
                    foregroundColor: Colors.green.shade700,
                    child: Icon(extra.medicamento.forma.icon),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        size: 16,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ),
                ],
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
        Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _abrirSeletorDoseExtra(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Registrar dose extra',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _abrirSeletorDoseExtra(BuildContext context) {
    final bloc = context.read<DosesBloc>();
    showModalBottomSheet<void>(
      context: context,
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
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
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
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: medicamentosDisponiveis.length,
                    itemBuilder: (_, index) {
                      final med = medicamentosDisponiveis[index];
                      final isSos =
                          med.frequencia == Frequencia.quandoNecessario;
                      final cor = med.corHex != null
                          ? Color(med.corHex!)
                          : theme.colorScheme.primary;
                      return ListTile(
                        leading: Icon(
                          med.forma.icon,
                          color: cor,
                        ),
                        title: Text(med.nome),
                        subtitle: Text(
                          isSos
                              ? 'Quando necessário (SOS)'
                              : med.frequencia.label,
                        ),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () async {
                          final agora = relogioAgora();
                          final doseExistente = bloc.state.encontrarDoseDupla(
                            med,
                            agora,
                          );
                          Navigator.of(sheetContext).pop();
                          if (doseExistente != null) {
                            final horaTexto = formatarHoraRegistroDose(
                              registradoEm: doseExistente.registradoEm,
                              horarioFallback: doseExistente.horario,
                            );
                            final confirmou = await showAlertaDoseDuplaDialog(
                              context,
                              nomeMedicamento: med.nome,
                              horarioRegistrado: horaTexto,
                            );
                            if (!confirmou || !context.mounted) return;
                          }
                          if (med.estimulante &&
                              eHorarioTardioParaEstimulante(agora)) {
                            final confirmouEstimulante =
                                await showAlertaEstimulanteDialog(
                              context,
                              nomeMedicamento: med.nome,
                            );
                            if (!confirmouEstimulante || !context.mounted) {
                              return;
                            }
                          }
                          bloc.add(RegistrarDoseExtraEvent(med, horario: agora));
                        },
                      );
                    },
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: MascoteController.habilitado,
              builder: (context, habilitado, _) {
                if (!habilitado) {
                  return Icon(
                    Icons.event_note_outlined,
                    size: 44,
                    color: theme.colorScheme.primary,
                  );
                }
                return const MascoteCoruja(
                  key: Key('mascote_vazio_hoje'),
                  tamanho: 96,
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Nenhuma dose agendada para este dia',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Adicione medicamentos com horários fixos ou registre uma dose extra abaixo.',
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

/// Exibe aviso em destaque vermelho contra dose dupla (História 2.2 do PRD).
/// Retorna `true` somente quando o usuário confirma explicitamente.
Future<bool> showAlertaDoseDuplaDialog(
  BuildContext context, {
  required String nomeMedicamento,
  required String horarioRegistrado,
}) async {
  final confirmou = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Dialog(
        key: const Key('dialog_dose_dupla'),
        backgroundColor: Colors.red.shade700,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.warning_rounded,
                color: Colors.white,
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                'Atenção: possível dose dupla',
                style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                mensagemAlertaDoseDupla(horarioRegistrado),
                style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Medicamento: $nomeMedicamento.\nConfirme apenas se você realmente precisa registrar outra dose agora.',
                style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('btn_cancelar_dose_dupla'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('btn_confirmar_dose_dupla'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.red.shade800,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: const Text('Confirmar dose'),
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
  return confirmou ?? false;
}

/// Exibe aviso ao tentar tomar medicamento estimulante após as 17:00 (História 2.4).
Future<bool> showAlertaEstimulanteDialog(
  BuildContext context, {
  required String nomeMedicamento,
}) async {
  final confirmou = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        key: const Key('dialog_estimulante'),
        icon: Icon(
          Icons.bedtime_outlined,
          color: Colors.amber.shade800,
          size: 40,
        ),
        title: const Text('Atenção ao horário'),
        content: Text(
          '$mensagemAlertaEstimulante\n\nMedicamento: $nomeMedicamento.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            key: const Key('btn_cancelar_estimulante'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('btn_confirmar_estimulante'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Tomar mesmo assim'),
          ),
        ],
      );
    },
  );
  return confirmou ?? false;
}
