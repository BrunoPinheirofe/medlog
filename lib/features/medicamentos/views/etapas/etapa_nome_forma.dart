import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../bloc/cadastro_medicamento_bloc.dart';
import '../../models/medicamento.dart';

class EtapaNomeForma extends StatefulWidget {
  const EtapaNomeForma({super.key});

  @override
  State<EtapaNomeForma> createState() => _EtapaNomeFormaState();
}

class _EtapaNomeFormaState extends State<EtapaNomeForma> {
  late final TextEditingController _nomeController;
  late final TextEditingController _doseController;

  static const List<String> _unidadesComuns = [
    'mg',
    'mcg',
    'g',
    'ml',
    'gotas',
    'comp.',
    'UI',
  ];

  static const List<Color> _coresDisponiveis = [
    Colors.indigo,
    Colors.blue,
    Colors.teal,
    Colors.green,
    Colors.amber,
    Colors.deepOrange,
    Colors.purple,
    Colors.pink,
  ];

  @override
  void initState() {
    super.initState();
    final state = context.read<CadastroMedicamentoBloc>().state;
    _nomeController = TextEditingController(text: state.nome);
    _doseController = TextEditingController(
      text: state.doseValor != null
          ? (state.doseValor! % 1 == 0
              ? state.doseValor!.toInt().toString()
              : state.doseValor!.toString())
          : '',
    );
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _doseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CadastroMedicamentoBloc, CadastroMedicamentoState>(
      listenWhen: (previous, current) =>
          previous.nome != current.nome || previous.doseValor != current.doseValor,
      listener: (context, state) {
        if (_nomeController.text != state.nome) {
          _nomeController.text = state.nome;
        }
        final doseTexto = state.doseValor != null
            ? (state.doseValor! % 1 == 0
                ? state.doseValor!.toInt().toString()
                : state.doseValor!.toString())
            : '';
        if (_doseController.text != doseTexto && !_doseController.selection.isValid) {
          _doseController.text = doseTexto;
        }
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final colors = context.medLogColors;
        final isNomeInvalido = state.tentouAvancar && !state.isNomeValido;

        return ListView(
          children: [
            Text(
              'Identificação do medicamento',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Informe o nome, dosagem e como o medicamento é usado.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _nomeController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nome do medicamento *',
                hintText: 'Ex: Sertralina, Ritalina, Escitalopram',
                prefixIcon: Icon(
                  state.forma.icon,
                  color: state.corHex != null
                      ? Color(state.corHex!)
                      : theme.colorScheme.primary,
                ),
                border: const OutlineInputBorder(),
                errorText: isNomeInvalido
                    ? 'Informe um nome válido com ao menos 2 caracteres'
                    : null,
              ),
              onChanged: (value) {
                context.read<CadastroMedicamentoBloc>().add(
                      UpdateNomeForma(value, state.forma),
                    );
              },
            ),
            const SizedBox(height: 18),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _doseController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Dose / Concentração',
                      hintText: 'Ex: 50',
                      prefixIcon: Icon(Icons.scale_outlined),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      final parsed = double.tryParse(value.replaceAll(',', '.'));
                      context.read<CadastroMedicamentoBloc>().add(
                            UpdateDosagem(parsed, state.doseUnidade),
                          );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _unidadesComuns.contains(state.doseUnidade)
                        ? state.doseUnidade
                        : _unidadesComuns.first,
                    decoration: const InputDecoration(
                      labelText: 'Unidade',
                      border: OutlineInputBorder(),
                    ),
                    items: _unidadesComuns.map((u) {
                      return DropdownMenuItem(
                        value: u,
                        child: Text(u),
                      );
                    }).toList(),
                    onChanged: (novaUnidade) {
                      if (novaUnidade != null) {
                        context.read<CadastroMedicamentoBloc>().add(
                              UpdateDosagem(state.doseValor, novaUnidade),
                            );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Toggle de medicamento estimulante (PRD 2.4)
            Material(
              color: state.estimulante
                  ? colors.atencaoFundo
                  : theme.colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: state.estimulante
                      ? colors.atencaoBorda
                      : theme.colorScheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                key: const Key('switch_estimulante'),
                secondary: Icon(
                  Icons.bolt,
                  color: state.estimulante
                      ? colors.atencaoTexto
                      : theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  'Este remédio é estimulante?',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: state.estimulante
                        ? colors.atencaoTexto
                        : theme.colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  'Mostraremos um aviso se você for tomar tarde da noite (padrão após as 17:00).',
                  style: TextStyle(
                    fontSize: 12,
                    color: state.estimulante
                        ? colors.atencaoTexto.withValues(alpha: 0.9)
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                value: state.estimulante,
                onChanged: (valor) {
                  context.read<CadastroMedicamentoBloc>().add(
                        UpdateEstimulante(valor),
                      );
                },
              ),
            ),
            const SizedBox(height: 22),

            Text(
              'Forma farmacêutica',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: FormaMedicamento.values.map((forma) {
                final isSelected = state.forma == forma;
                return ChoiceChip(
                  avatar: Icon(
                    forma.icon,
                    size: 18,
                    color: isSelected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.primary,
                  ),
                  label: Text(
                    forma.label,
                    style: TextStyle(
                      color: isSelected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  selectedColor: theme.colorScheme.primary,
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      context.read<CadastroMedicamentoBloc>().add(
                            UpdateNomeForma(state.nome, forma),
                          );
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 22),

            Row(
              children: [
                Text(
                  'Cor do medicamento',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  '(opcional)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _coresDisponiveis.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final cor = _coresDisponiveis[index];
                  final corValor = cor.toARGB32();
                  final isSelected = state.corHex == corValor;
                  return InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () {
                      context.read<CadastroMedicamentoBloc>().add(
                            UpdateCor(isSelected ? null : corValor),
                          );
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? theme.colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? theme.colorScheme.surface
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, size: 18, color: Colors.white)
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
