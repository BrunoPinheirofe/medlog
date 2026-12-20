import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/cadastro_medicamento_bloc.dart';
import '../../domain/schedule_calculator.dart';
import '../../models/medicamento.dart';

class EtapaFrequencia extends StatefulWidget {
  const EtapaFrequencia({super.key});

  @override
  State<EtapaFrequencia> createState() => _EtapaFrequenciaState();
}

class _EtapaFrequenciaState extends State<EtapaFrequencia> {
  static const List<Frequencia> _frequenciasExibidas = [
    Frequencia.umaVez,
    Frequencia.duasVezes,
    Frequencia.tresVezes,
    Frequencia.quatroVezes,
    Frequencia.intervaloHoras,
    Frequencia.quandoNecessario,
  ];

  static const List<int> _intervalosSugeridos = [4, 6, 8, 12];

  late final TextEditingController _intervaloController;
  late final TextEditingController _duracaoController;

  @override
  void initState() {
    super.initState();
    final state = context.read<CadastroMedicamentoBloc>().state;
    _intervaloController = TextEditingController(
      text: state.intervaloHoras?.toString() ?? '8',
    );
    _duracaoController = TextEditingController(
      text: state.duracaoDias?.toString() ?? '7',
    );
  }

  @override
  void dispose() {
    _intervaloController.dispose();
    _duracaoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CadastroMedicamentoBloc, CadastroMedicamentoState>(
      listenWhen: (previous, current) =>
          previous.intervaloHoras != current.intervaloHoras ||
          previous.duracaoDias != current.duracaoDias,
      listener: (context, state) {
        final intervaloTexto = state.intervaloHoras?.toString() ?? '';
        if (intervaloTexto.isNotEmpty && _intervaloController.text != intervaloTexto) {
          _intervaloController.text = intervaloTexto;
          _intervaloController.selection =
              TextSelection.collapsed(offset: _intervaloController.text.length);
        }
        final duracaoTexto = state.duracaoDias?.toString() ?? '';
        if (duracaoTexto.isNotEmpty && _duracaoController.text != duracaoTexto) {
          _duracaoController.text = duracaoTexto;
          _duracaoController.selection =
              TextSelection.collapsed(offset: _duracaoController.text.length);
        }
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final isIntervaloInvalido = state.tentouAvancar && !state.isFrequenciaValida;

        return ListView(
          children: [
            Text(
              'Frequência e duração',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Escolha a periodicidade das doses e se é um tratamento contínuo ou temporário.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),

            ..._frequenciasExibidas.map((freq) {
              final isSelected = state.frequencia == freq;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    context.read<CadastroMedicamentoBloc>().add(
                          UpdateFrequencia(
                            freq,
                            intervaloHoras: freq == Frequencia.intervaloHoras
                                ? (state.intervaloHoras ?? 8)
                                : null,
                          ),
                        );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                          : theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                freq.label,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight:
                                      isSelected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                freq.subtitulo,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurfaceVariant,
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
            }),

            if (state.frequencia == Frequencia.intervaloHoras) ...[
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A cada quantas horas?',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: _intervalosSugeridos.map((intervalo) {
                          final isAtivo = state.intervaloHoras == intervalo;
                          return ChoiceChip(
                            label: Text(
                              'A cada ${intervalo}h',
                              style: TextStyle(
                                color: isAtivo
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            selectedColor: theme.colorScheme.primary,
                            selected: isAtivo,
                            onSelected: (selected) {
                              if (selected) {
                                _intervaloController.text = intervalo.toString();
                                context.read<CadastroMedicamentoBloc>().add(
                                      UpdateFrequencia(
                                        Frequencia.intervaloHoras,
                                        intervaloHoras: intervalo,
                                      ),
                                    );
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _intervaloController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Ou digite outro intervalo',
                          suffixText: 'horas',
                          border: const OutlineInputBorder(),
                          errorText: isIntervaloInvalido
                              ? 'Informe um intervalo entre 1 e 24 horas'
                              : null,
                        ),
                        onChanged: (value) {
                          final horas = int.tryParse(value);
                          context.read<CadastroMedicamentoBloc>().add(
                                UpdateFrequencia(
                                  state.frequencia,
                                  intervaloHoras: horas,
                                ),
                              );
                        },
                      ),
                      if (state.intervaloHoras != null &&
                          state.intervaloHoras! > 0 &&
                          state.intervaloHoras! <= 24) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: theme.colorScheme.primary),
                            const SizedBox(width: 6),
                            Text(
                              'Equivale a ~${ScheduleCalculator.calcularDosesPorDia(Frequencia.intervaloHoras, state.intervaloHoras)} doses por dia',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 12),

            Text(
              'Início e duração do tratamento',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _SeletorDataInicioTratamento(
              dataInicio: state.dataInicio,
              onSelectData: (novaData) {
                context.read<CadastroMedicamentoBloc>().add(
                      UpdateTratamentoDuracao(
                        usoContinuo: state.usoContinuo,
                        duracaoDias: state.duracaoDias,
                        dataInicio: novaData,
                      ),
                    );
              },
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  label: Text('Uso contínuo'),
                  icon: Icon(Icons.all_inclusive),
                ),
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Temporário'),
                  icon: Icon(Icons.date_range),
                ),
              ],
              selected: {state.usoContinuo},
              onSelectionChanged: (novaSelecao) {
                final usoContinuo = novaSelecao.first;
                if (!usoContinuo && (state.duracaoDias == null)) {
                  _duracaoController.text = '7';
                }
                context.read<CadastroMedicamentoBloc>().add(
                      UpdateTratamentoDuracao(
                        usoContinuo: usoContinuo,
                        duracaoDias: usoContinuo ? null : (state.duracaoDias ?? 7),
                      ),
                    );
              },
            ),

            if (!state.usoContinuo) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _duracaoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quantidade de dias',
                  suffixText: 'dias',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.timer_outlined),
                ),
                onChanged: (value) {
                  final dias = int.tryParse(value);
                  context.read<CadastroMedicamentoBloc>().add(
                        UpdateTratamentoDuracao(
                          usoContinuo: false,
                          duracaoDias: dias,
                        ),
                      );
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [7, 10, 14].map((dias) {
                  final ativo = state.duracaoDias == dias;
                  return ChoiceChip(
                    label: Text(
                      '$dias dias',
                      style: TextStyle(
                        color: ativo
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    selectedColor: theme.colorScheme.primary,
                    selected: ativo,
                    onSelected: (_) {
                      _duracaoController.text = dias.toString();
                      context.read<CadastroMedicamentoBloc>().add(
                            UpdateTratamentoDuracao(
                              usoContinuo: false,
                              duracaoDias: dias,
                            ),
                          );
                    },
                  );
                }).toList(),
              ),
              if (state.duracaoDias != null && state.duracaoDias! > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Término previsto: ${_formatarDataPtBr(_calcularDataFim(state.dataInicio, state.duracaoDias!))}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

DateTime _normalizarData(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _calcularDataFim(DateTime? dataInicio, int duracaoDias) {
  final inicio = _normalizarData(dataInicio ?? DateTime.now());
  return DateTime(inicio.year, inicio.month, inicio.day + duracaoDias - 1);
}

String _formatarDataPtBr(DateTime data) {
  final d = data.day.toString().padLeft(2, '0');
  final m = data.month.toString().padLeft(2, '0');
  final y = data.year.toString().padLeft(4, '0');
  return '$d/$m/$y';
}

class _SeletorDataInicioTratamento extends StatelessWidget {
  const _SeletorDataInicioTratamento({
    required this.dataInicio,
    required this.onSelectData,
  });

  final DateTime? dataInicio;
  final ValueChanged<DateTime> onSelectData;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hoje = _normalizarData(DateTime.now());
    final dataEfetiva = _normalizarData(dataInicio ?? hoje);
    final isHoje = dataEfetiva == hoje;
    final textoData = isHoje
        ? 'Hoje (${_formatarDataPtBr(dataEfetiva)})'
        : _formatarDataPtBr(dataEfetiva);

    return InkWell(
      key: const Key('seletor_data_inicio_tratamento'),
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final selecionada = await showDatePicker(
          context: context,
          initialDate: dataEfetiva,
          firstDate: DateTime(hoje.year - 5),
          lastDate: DateTime(hoje.year + 5),
          helpText: 'Início do tratamento',
          cancelText: 'Cancelar',
          confirmText: 'Confirmar',
        );
        if (selecionada != null) {
          onSelectData(_normalizarData(selecionada));
        }
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Início do tratamento',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.event_outlined),
          suffixIcon: Icon(Icons.edit_calendar_outlined),
        ),
        child: Text(
          textoData,
          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
