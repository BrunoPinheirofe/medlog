import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/alarme_scheduler.dart';
import '../bloc/alarme_config_bloc.dart';
import '../models/alarme_config.dart';
import '../repositories/alarme_config_repository.dart';
import '../repositories/alarme_config_repository_sqflite.dart';

/// Rótulos pt-BR dos sons gentis (FR-012).
const Map<String, String> nomesDosSons = {
  'padrao': 'Padrão',
  'suave': 'Suave',
  'sino': 'Sino',
};

const List<int> minutosAdiamentoOpcoes = [5, 10, 15, 30];

/// Prévia do som: abstração para testes; real usa `audioplayers` com o asset.
abstract class AlarmePrevista {
  Future<void> tocar(String som);
  Future<void> parar();
}

class AlarmePrevistaAudio implements AlarmePrevista {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> tocar(String som) async {
    await _player.stop();
    await _player.play(AssetSource('sounds/$som.wav'));
  }

  @override
  Future<void> parar() => _player.stop();
}

/// Configuração do alarme sonoro de medicamentos (US3, rota `/alarme/config`).
class AlarmeConfigPage extends StatelessWidget {
  const AlarmeConfigPage({super.key, this.repositorio, this.previa});

  final AlarmeConfigRepository? repositorio;
  final AlarmePrevista? previa;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AlarmeConfigBloc(
        repositorio: repositorio ?? AlarmeConfigRepositorySqflite(),
        scheduler: AlarmeScheduler.instance,
      )..add(const CarregarConfig()),
      child: _AlarmeConfigView(previa: previa ?? AlarmePrevistaAudio()),
    );
  }
}

class _AlarmeConfigView extends StatefulWidget {
  const _AlarmeConfigView({required this.previa});

  final AlarmePrevista previa;

  @override
  State<_AlarmeConfigView> createState() => _AlarmeConfigViewState();
}

class _AlarmeConfigViewState extends State<_AlarmeConfigView> {
  @override
  void dispose() {
    widget.previa.parar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Alarme de medicamentos')),
      body: BlocBuilder<AlarmeConfigBloc, AlarmeConfigState>(
        builder: (context, state) {
          final config = state.config;
          final habilitado = config.habilitado;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'O alarme toca no horário de cada dose, sem limite de adiamentos. '
                'Escolha quando ouvir um som e quando preferir só a notificação.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Alarme sonoro'),
                subtitle: Text(habilitado
                    ? 'Um som gentil toca no horário da dose.'
                    : 'O alarme sonoro está desativado.'),
                value: habilitado,
                onChanged: (_) {
                  context.read<AlarmeConfigBloc>().add(const AlternarSom());
                },
              ),
              const Divider(),
              Text('Sons do alarme', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (!habilitado) ...[
                Text(
                  'O alarme sonoro está desativado. Ligue para escolher um som.',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                ),
              ] else
                for (final som in sonsAlarmeDisponiveis)
                  ListTile(
                    title: Text(nomesDosSons[som] ?? som),
                    leading: config.som == som
                        ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                        : const Icon(Icons.radio_button_unchecked),
                    trailing: IconButton(
                      icon: const Icon(Icons.play_arrow),
                      tooltip: 'Ouvir prévia',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => widget.previa.tocar(som),
                    ),
                    onTap: () {
                      context.read<AlarmeConfigBloc>().add(AlterarSom(som));
                      unawaited(widget.previa.tocar(som));
                    },
                  ),
              const Divider(height: 24),
              Text('Adiamento do alarme', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: minutosAdiamentoOpcoes.map((minutos) {
                  final isSelecionado = config.minutosAdiamento == minutos;
                  return ChoiceChip(
                    label: Text('$minutos min'),
                    labelStyle: TextStyle(
                      fontWeight: isSelecionado ? FontWeight.w600 : FontWeight.w500,
                      color: isSelecionado
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface,
                    ),
                    selected: isSelecionado,
                    onSelected: (_) {
                      context
                          .read<AlarmeConfigBloc>()
                          .add(AlterarMinutosAdiamento(minutos));
                    },
                    selectedColor: theme.colorScheme.primary,
                    checkmarkColor: theme.colorScheme.onPrimary,
                    backgroundColor: theme.colorScheme.surfaceContainerLow,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Vibração do alarme'),
                subtitle: Text(config.vibracaoHabilitada
                    ? 'Vibração suave ao disparo do alarme.'
                    : 'Nenhuma vibração no alarme.'),
                value: config.vibracaoHabilitada,
                onChanged: (_) {
                  context.read<AlarmeConfigBloc>().add(const AlternarVibracao());
                },
              ),
              if (state.status == AlarmeConfigStatus.erro) ...[
                const SizedBox(height: 12),
                Text(
                  state.erro ?? 'Algo deu errado. Tente de novo em instantes.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
