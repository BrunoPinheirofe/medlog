import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/alarme_inapp_service.dart';
import '../../../features/medicamentos/models/medicamento.dart';
/// Abstração de reprodução do som do alarme (facilita widget tests).
abstract class AlarmeTocaSom {
  Future<void> tocar(String somId);
  Future<void> parar();
}

/// Reprodução real via asset `sounds/<som>.wav`, em loop.
class AlarmeTocaSomAudio implements AlarmeTocaSom {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> tocar(String somId) async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource('sounds/$somId.wav'));
  }

  @override
  Future<void> parar() => _player.stop();
}

const List<int> minutosAdiamentoOpcoes = [5, 10, 15, 30];

/// Ciclo do alarme em primeiro plano: som por 60 s, re-toque a cada 5 min,
/// sem limite — até o usuário agir (FR-014/FR-015).
class AlarmePage extends StatefulWidget {
  const AlarmePage({
    super.key,
    this.service,
    this.tocaSom,
  });

  final AlarmeInappService? service;
  final AlarmeTocaSom? tocaSom;

  @override
  State<AlarmePage> createState() => _AlarmePageState();
}

class _AlarmePageState extends State<AlarmePage> {
  static const _duracaoSom = Duration(seconds: 60);
  static const _intervaloRetoque = Duration(minutes: 5);

  AlarmeInappService get _service => widget.service ?? AlarmeInappService.instance;
  late final AlarmeTocaSom _tocaSom = widget.tocaSom ?? AlarmeTocaSomAudio();

  Timer? _timerPararSom;
  Timer? _timerReToque;

  @override
  void initState() {
    super.initState();
    _tocar();
    _timerPararSom = Timer(_duracaoSom, _pararSom);
    _timerReToque = Timer.periodic(_intervaloRetoque, (_) => _tocar());
  }

  Future<void> _tocar() async {
    final config = _service.configAtual;
    if (!config.habilitado) return;
    try {
      await _tocaSom.parar();
      await _tocaSom.tocar(config.som);
    } catch (_) {
      // Sem áudio disponível: o alarme continua visual (não bloqueia o fluxo).
    }
    _timerPararSom?.cancel();
    _timerPararSom = Timer(_duracaoSom, _pararSom);
  }

  Future<void> _pararSom() async {
    try {
      await _tocaSom.parar();
    } catch (_) {
      // Ignora falha ao parar áudio se o player já estiver indisponível.
    }
  }

  @override
  void dispose() {
    _timerPararSom?.cancel();
    _timerReToque?.cancel();
    unawaited(_pararSom());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disparo = _service.disparoAtivo;
    final theme = Theme.of(context);
    final h = disparo?.horario.hour.toString().padLeft(2, '0') ?? '';
    final m = disparo?.horario.minute.toString().padLeft(2, '0') ?? '';

    return PopScope(
      canPop: false, // alarme só encerra com ação do usuário (tomei/adiar)
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.medication,
                    size: 72,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Hora do seu medicamento',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$h:$m',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (disparo != null)
                    for (final item in disparo.itens)
                      if (!item.isTomada && !item.isPulada && !item.silenciada)
                        Card(
                          child: ListTile(
                            leading: Icon(item.medicamento.forma.icon),
                            title: Text(item.medicamento.nome),
                            subtitle: item.medicamento.descricaoDose.isEmpty
                                ? null
                                : Text(item.medicamento.descricaoDose),
                          ),
                        ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: const Key('btn_tomei_alarme'),
                    onPressed: () => _executarAcao(_service.tomada),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Tomei'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildAdiarButton(context),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    key: const Key('btn_pular_alarme'),
                    onPressed: () => _executarAcao(_service.pulada),
                    icon: const Icon(Icons.skip_next_outlined),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Pular dose'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sem pressa — esta dose continua aqui quando você puder.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdiarButton(BuildContext context) {
    final config = _service.configAtual;
    final minutosAdiamento = config.minutosAdiamento;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('btn_adiar_alarme'),
            onPressed: () => _executarAcao(() => _service.adiado(minutos: minutosAdiamento)),
            icon: const Icon(Icons.snooze),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Adiar $minutosAdiamento min'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<int>(
          key: const Key('btn_opcoes_adiar'),
          tooltip: 'Outro tempo de adiamento',
          icon: const Icon(Icons.arrow_drop_down),
          onSelected: (minutos) => _executarAcao(() => _service.adiado(minutos: minutos)),
          itemBuilder: (context) => [
            for (final m in minutosAdiamentoOpcoes)
              PopupMenuItem(
                value: m,
                child: Text('$m min${m == minutosAdiamento ? ' (padrão)' : ''}'),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _executarAcao(Future<void> Function() acao) async {
    await _pararSom();
    await acao();
    if (mounted) Navigator.of(context).pop();
  }
}
