import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/modais_seguranca.dart';
import '../alarme/models/alarme_config.dart';
import '../alarme/repositories/alarme_config_repository.dart';
import '../alarme/repositories/alarme_config_repository_sqflite.dart';
import '../alarme/views/alarme_config_page.dart';

/// Tela de Configurações do MVP (PRD 2.3, 2.4 e Seção 3.5).
class ConfiguracoesPage extends StatefulWidget {
  const ConfiguracoesPage({super.key, this.repository});

  final AlarmeConfigRepository? repository;

  @override
  State<ConfiguracoesPage> createState() => _ConfiguracoesPageState();
}

class _ConfiguracoesPageState extends State<ConfiguracoesPage> {
  AlarmeConfigRepository get _repo =>
      widget.repository ?? const AlarmeConfigRepositorySqflite();

  AlarmeConfig _config = const AlarmeConfig();
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final cfg = await _repo.carregar();
      if (!mounted) return;
      setState(() {
        _config = cfg;
        _carregando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _carregando = false);
    }
  }

  Future<void> _salvar(AlarmeConfig nova) async {
    setState(() => _config = nova);
    try {
      await _repo.salvar(nova);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a configuração.')),
        );
    }
  }

  TimeOfDay _parseHoraCorte(String hhmm) {
    final partes = hhmm.split(':');
    final h = int.tryParse(partes.first) ?? 17;
    final m = partes.length > 1 ? (int.tryParse(partes[1]) ?? 0) : 0;
    return TimeOfDay(hour: h, minute: m);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Alertas e Alarme
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: Text(
                            'Alertas e alarme',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SwitchListTile(
                          key: const Key('switch_alertas_criticos'),
                          title: const Text('Alertas críticos (furar Não Perturbe)'),
                          subtitle: Text(
                            _config.alertasCriticosHabilitado
                                ? 'Preferência salva. A permissão nativa do Android para furar o modo Não Perturbe será ativada em etapa futura ou nas configurações do sistema.'
                                : 'Os alarmes respeitam o modo Não Perturbe do aparelho.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          value: _config.alertasCriticosHabilitado,
                          onChanged: (valor) {
                            _salvar(_config.copyWith(alertasCriticosHabilitado: valor));
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          key: const Key('tile_alarme_config'),
                          leading: Icon(
                            Icons.alarm,
                            color: theme.colorScheme.primary,
                          ),
                          title: const Text('Som, vibração e adiamento'),
                          subtitle: Text(
                            'Adiar por ${_config.minutosAdiamento} min',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AlarmeConfigPage(
                                  repositorio: widget.repository,
                                ),
                              ),
                            );
                            if (mounted) {
                              _carregar();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Segurança da Medicação
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: Text(
                            'Segurança da medicação',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ListTile(
                          key: const Key('tile_horario_corte_estimulante'),
                          leading: Icon(
                            Icons.bedtime_outlined,
                            color: colors.atencaoTexto,
                          ),
                          title: const Text('Horário de corte para estimulantes'),
                          subtitle: Text(
                            'Exibe aviso ao tomar remédio estimulante após este horário.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.atencaoFundo,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _config.horarioCorteEstimulante,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: colors.atencaoTexto,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          onTap: () async {
                            final selecionado = await showTimePicker(
                              context: context,
                              initialTime: _parseHoraCorte(_config.horarioCorteEstimulante),
                              helpText: 'Horário de corte para estimulantes',
                            );
                            if (selecionado != null && mounted) {
                              await _salvar(
                                _config.copyWith(
                                  horarioCorteEstimulante: formatarHoraMinuto(selecionado),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Aparência
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aparência',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<ThemeMode>(
                          valueListenable: ThemeModeController.mode,
                          builder: (context, modo, _) {
                            return SizedBox(
                              width: double.infinity,
                              child: SegmentedButton<ThemeMode>(
                                key: const Key('seletor_tema'),
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(
                                    value: ThemeMode.system,
                                    label: Text('Sistema'),
                                  ),
                                  ButtonSegment(
                                    value: ThemeMode.light,
                                    label: Text('Claro'),
                                  ),
                                  ButtonSegment(
                                    value: ThemeMode.dark,
                                    label: Text('Escuro'),
                                  ),
                                ],
                                selected: {modo},
                                onSelectionChanged: (nova) {
                                  if (nova.isNotEmpty) {
                                    ThemeModeController.mode.value = nova.first;
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // 4. Privacidade 100% offline (permanente)
                Card(
                  key: const Key('card_privacidade_offline'),
                  color: colors.sucessoFundo,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: colors.sucessoTexto.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          color: colors.sucessoTexto,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '100% offline e privado',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colors.sucessoTexto,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Seus remédios, fotos e check-ins ficam salvos somente neste celular e nunca saem para a internet.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                  color: colors.sucessoTexto,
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
            ),
    );
  }
}
