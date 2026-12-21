import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/mascote_coruja.dart';

import '../../checkin/models/checkin.dart';
import '../../checkin/models/metricas_checkin.dart';
import '../../checkin/repositories/checkin_repository.dart';
import '../../doses/models/registro_dose.dart';
import '../../doses/repositories/dose_repository.dart';
import '../../medicamentos/domain/schedule_calculator.dart';
import '../../medicamentos/repositories/medicamento_repository.dart';
import '../bloc/historico_bloc.dart';

/// Tela de Histórico simples do MVP (sem gráficos complexos).
class HistoricoPage extends StatelessWidget {
  const HistoricoPage({
    super.key,
    this.medicamentoRepository,
    this.doseRepository,
    this.checkinRepository,
    this.relogioHoje,
  });

  final MedicamentoRepository? medicamentoRepository;
  final DoseRepository? doseRepository;
  final CheckinRepository? checkinRepository;
  final DateTime Function()? relogioHoje;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HistoricoBloc(
        medicamentoRepository: medicamentoRepository,
        doseRepository: doseRepository,
        checkinRepository: checkinRepository,
        relogioHoje: relogioHoje,
      )..add(const LoadHistorico()),
      child: _HistoricoView(relogioHoje: relogioHoje ?? DateTime.now),
    );
  }
}

class _HistoricoView extends StatelessWidget {
  const _HistoricoView({required this.relogioHoje});

  final DateTime Function() relogioHoje;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<HistoricoBloc, HistoricoState>(
      builder: (context, state) {
        if (state.status == HistoricoStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == HistoricoStatus.failure) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                state.errorMessage ?? 'Erro ao carregar histórico.',
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (state.dias.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: MascoteController.habilitado,
                    builder: (context, habilitado, _) {
                      if (!habilitado) {
                        return Icon(
                          Icons.history_outlined,
                          size: 56,
                          color: theme.colorScheme.outline,
                        );
                      }
                      return const MascoteCoruja(
                        key: Key('mascote_vazio_historico'),
                        tamanho: 112,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Seu histórico começa aqui',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Conforme você registrar doses e check-ins diários, '
                    'eles aparecerão reunidos neste espaço.',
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

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HistoricoBloc>().add(const LoadHistorico());
          },
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: state.dias.length,
            itemBuilder: (context, index) {
              final dia = state.dias[index];
              return _CardDiaHistorico(
                dia: dia,
                hoje: relogioHoje(),
              );
            },
          ),
        );
      },
    );
  }
}

class _CardDiaHistorico extends StatelessWidget {
  const _CardDiaHistorico({required this.dia, required this.hoje});

  final DiaHistorico dia;
  final DateTime hoje;

  String _formatarTituloDia() {
    final dataDia = DateTime(dia.data.year, dia.data.month, dia.data.day);
    final dataHoje = DateTime(hoje.year, hoje.month, hoje.day);
    final dd = dia.data.day.toString().padLeft(2, '0');
    final mm = dia.data.month.toString().padLeft(2, '0');
    final yyyy = dia.data.year.toString().padLeft(4, '0');

    if (dataDia == dataHoje) return 'Hoje • $dd/$mm';
    if (dataDia == dataHoje.subtract(const Duration(days: 1))) {
      return 'Ontem • $dd/$mm';
    }
    return '$dd/$mm/$yyyy';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _formatarTituloDia(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (dia.doses.isNotEmpty)
                  Text(
                    '${dia.totalTomadas} tomada${dia.totalTomadas == 1 ? '' : 's'}'
                    '${dia.totalPuladas > 0 ? ' • ${dia.totalPuladas} pulada${dia.totalPuladas == 1 ? '' : 's'}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (dia.doses.isNotEmpty) ...[
              const Divider(height: 20),
              for (final item in dia.doses) _LinhaDoseHistorico(item: item),
            ],
            if (dia.checkin != null) ...[
              const Divider(height: 20),
              _ResumoCheckinHistorico(checkin: dia.checkin!),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinhaDoseHistorico extends StatelessWidget {
  const _LinhaDoseHistorico({required this.item});

  final DoseHistoricoItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTomada = item.registro.status == StatusDose.tomada;
    final horario = ScheduleCalculator.formatar(item.registro.horario);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isTomada ? Icons.check_circle : Icons.remove_circle_outline,
            size: 18,
            color: isTomada ? Colors.green.shade700 : theme.colorScheme.outline,
          ),
          const SizedBox(width: 10),
          Text(
            horario,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              item.nomeMedicamento,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (item.registro.extra)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Extra',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            Text(
              isTomada ? 'Tomada' : 'Pulada',
              style: theme.textTheme.bodySmall?.copyWith(
                color: isTomada
                    ? Colors.green.shade700
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _ResumoCheckinHistorico extends StatelessWidget {
  const _ResumoCheckinHistorico({required this.checkin});

  final Checkin checkin;

  NivelMetrica? _buscarNivel(List<NivelMetrica> opcoes, int? valor) {
    if (valor == null) return null;
    for (final n in opcoes) {
      if (n.valor == valor) return n;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final humor = _buscarNivel(MetricasCheckin.humor, checkin.humor);
    final ansiedade = _buscarNivel(MetricasCheckin.ansiedade, checkin.ansiedade);
    final foco = _buscarNivel(MetricasCheckin.foco, checkin.foco);
    final energia = _buscarNivel(MetricasCheckin.energia, checkin.energia);
    final sono = _buscarNivel(MetricasCheckin.sono, checkin.qualidadeSono);

    final chips = <String>[
      if (humor != null) '${humor.emoji} Humor: ${humor.label}',
      if (ansiedade != null) '${ansiedade.emoji} Ansiedade: ${ansiedade.label}',
      if (foco != null) '${foco.emoji} Foco: ${foco.label}',
      if (energia != null) '${energia.emoji} Energia: ${energia.label}',
      if (sono != null) '${sono.emoji} Sono: ${sono.label}',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Check-in do dia',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final texto in chips)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(texto, style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ],
        if (checkin.efeitosColaterais.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Efeitos: ${checkin.efeitosColaterais.map((e) => '${e.nome} (${e.intensidade.label})').join(', ')}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (checkin.notas != null && checkin.notas!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            checkin.notas!.trim(),
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
