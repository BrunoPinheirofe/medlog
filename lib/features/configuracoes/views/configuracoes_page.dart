import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/alarme_scheduler.dart';
import '../../../core/widgets/mascote_coruja.dart';
import '../../alarme/bloc/alarme_config_bloc.dart';
import '../../alarme/repositories/alarme_config_repository.dart';
import '../../alarme/repositories/alarme_config_repository_sqflite.dart';
import '../../alarme/views/alarme_config_page.dart';

/// Tela de Configurações do MVP (Histórias 2.3 e item 5 de pendências).
class ConfiguracoesPage extends StatelessWidget {
  const ConfiguracoesPage({
    super.key,
    this.repositorio,
    this.scheduler,
  });

  final AlarmeConfigRepository? repositorio;
  final AlarmeScheduler? scheduler;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AlarmeConfigBloc(
        repositorio: repositorio ?? const AlarmeConfigRepositorySqflite(),
        scheduler: scheduler ?? AlarmeScheduler.instance,
      )..add(const CarregarConfig()),
      child: const _ConfiguracoesView(),
    );
  }
}

class _ConfiguracoesView extends StatelessWidget {
  const _ConfiguracoesView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: BlocBuilder<AlarmeConfigBloc, AlarmeConfigState>(
        builder: (context, state) {
          final config = state.config;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Alertas e Notificações',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      key: const Key('switch_alertas_criticos'),
                      secondary: Icon(
                        Icons.notifications_active_outlined,
                        color: config.alertasCriticos
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: const Text(
                        'Alertas críticos (furar o Não Perturbe)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Usa um canal de alta prioridade para tentar tocar mesmo no silencioso.',
                      ),
                      value: config.alertasCriticos,
                      onChanged: (_) {
                        context
                            .read<AlarmeConfigBloc>()
                            .add(const AlternarAlertasCriticos());
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.music_note_outlined),
                      title: const Text('Som, vibração e adiamento'),
                      subtitle: Text(
                        config.habilitado
                            ? 'Alarme ativo • adiar ${config.minutosAdiamento} min'
                            : 'Alarme sonoro desativado',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final bloc = context.read<AlarmeConfigBloc>();
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AlarmeConfigPage(),
                          ),
                        );
                        bloc.add(const CarregarConfig());
                      },
                    ),
                  ],
                ),
              ),
              if (config.alertasCriticos) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No Android, autorize o acesso ao "Não Perturbe" nas configurações '
                          'do sistema se o aparelho continuar silenciando os alarmes. '
                          'No iOS, alertas críticos dependem de permissão especial da Apple '
                          'e usam o nível "Sensível ao tempo" como alternativa.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (state.status == AlarmeConfigStatus.erro) ...[
                const SizedBox(height: 12),
                Text(
                  state.erro ?? 'Não foi possível salvar a configuração agora.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Mascote',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: ValueListenableBuilder<bool>(
                  valueListenable: MascoteController.habilitado,
                  builder: (context, habilitado, _) {
                    return SwitchListTile(
                      key: const Key('switch_mascote_animado'),
                      secondary: habilitado
                          ? const MascoteCoruja(
                              tamanho: 36,
                              animar: false,
                              permitirToque: false,
                            )
                          : Icon(
                              Icons.pets_outlined,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                      title: const Text(
                        'Mostrar corujinha animada',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Aparece nos estados vazios e dá espiadinhas discretas pelo app.',
                      ),
                      value: habilitado,
                      onChanged: (valor) {
                        MascoteController.habilitado.value = valor;
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Privacidade',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                key: const Key('card_privacidade_offline'),
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Seus dados ficam só no seu aparelho',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'O MedLog funciona 100% offline. Seus medicamentos, '
                              'horários, fotos e registros de humor nunca são enviados '
                              'para a internet ou para terceiros.',
                              style: theme.textTheme.bodyMedium?.copyWith(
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
            ],
          );
        },
      ),
    );
  }
}
