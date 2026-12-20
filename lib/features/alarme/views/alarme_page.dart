import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/alarme_inapp_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modais_seguranca.dart';
import '../../../features/doses/models/registro_dose.dart';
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
    this.agoraProvider,
  });

  final AlarmeInappService? service;
  final AlarmeTocaSom? tocaSom;
  final TimeOfDay Function()? agoraProvider;

  @override
  State<AlarmePage> createState() => _AlarmePageState();
}

class _AlarmePageState extends State<AlarmePage> {
  static const _duracaoSom = Duration(seconds: 60);
  static const _intervaloRetoque = Duration(minutes: 5);

  AlarmeInappService get _service => widget.service ?? AlarmeInappService.instance;
  late final AlarmeTocaSom _tocaSom = widget.tocaSom ?? AlarmeTocaSomAudio();
  TimeOfDay Function() get _agora => widget.agoraProvider ?? TimeOfDay.now;

  Timer? _timerPararSom;
  Timer? _timerReToque;
  bool _somTocando = false;
  final Set<String> _selecionados = {};
  bool _selecaoInicializada = false;

  @override
  void initState() {
    super.initState();
    _inicializarSelecao();
    _tocar();
    _timerReToque = Timer.periodic(_intervaloRetoque, (_) => _tocar());
  }

  void _inicializarSelecao() {
    final disparo = _service.disparoAtivo;
    if (disparo == null || _selecaoInicializada) return;
    _selecaoInicializada = true;
    for (final item in disparo.itens) {
      if (!item.isTomada && !item.isPulada && !item.silenciada) {
        _selecionados.add(item.medicamento.id);
      }
    }
  }

  Future<void> _tocar() async {
    final config = _service.configAtual;
    if (!config.habilitado) {
      if (mounted) setState(() => _somTocando = false);
      return;
    }
    try {
      await _tocaSom.parar();
      await _tocaSom.tocar(config.som);
      if (mounted) setState(() => _somTocando = true);
    } catch (_) {
      // Sem áudio disponível: o alarme continua visual (não bloqueia o fluxo).
      if (mounted) setState(() => _somTocando = false);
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
    if (mounted) {
      setState(() => _somTocando = false);
    }
  }

  @override
  void dispose() {
    _timerPararSom?.cancel();
    _timerReToque?.cancel();
    unawaited(_pararSom());
    super.dispose();
  }

  Future<void> _aoTocarTomei() async {
    final disparo = _service.disparoAtivo;
    if (disparo == null) {
      await _executarAcao(_service.tomada);
      return;
    }

    final pendentes = disparo.itens
        .where((i) => !i.isTomada && !i.isPulada && !i.silenciada)
        .toList();
    final idsAlvo = pendentes.length > 1
        ? _selecionados
        : pendentes.map((i) => i.medicamento.id).toSet();

    if (pendentes.length > 1 && idsAlvo.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Selecione ao menos um medicamento.')),
        );
      return;
    }

    final escolhidos = disparo.itens
        .where((i) => idsAlvo.contains(i.medicamento.id))
        .toList();

    // Trava de dose dupla (PRD 2.2)
    final jaTomados = escolhidos.where((i) => i.isTomada).toList();
    if (jaTomados.isNotEmpty) {
      final item = jaTomados.first;
      final horaRef = item.registradoEm != null
          ? formatarTimestampHora(item.registradoEm!)
          : formatarHoraMinuto(disparo.horario);
      final ok = await confirmarDoseDupla(
        context,
        nomeMedicamento: item.medicamento.nome,
        horarioRegistrado: horaRef,
      );
      if (!ok || !mounted) return;
    }

    // Trava de estimulante após horário de corte (PRD 2.4)
    final agora = _agora();
    final corte = _service.configAtual.horarioCorteEstimulante;
    final estimulantesTarde = escolhidos
        .where((i) => i.medicamento.estimulante && horarioAposCorte(agora, corte))
        .toList();
    if (estimulantesTarde.isNotEmpty) {
      final nomes = estimulantesTarde.map((i) => i.medicamento.nome).join(', ');
      final ok = await confirmarEstimulanteNoite(
        context,
        nomeMedicamento: nomes,
        horarioCorte: corte,
        horarioAtual: formatarHoraMinuto(agora),
      );
      if (!ok || !mounted) return;
    }

    await _executarAcao(
      () => _service.tomada(
        medicamentoIds: pendentes.length > 1 ? idsAlvo : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disparo = _service.disparoAtivo;
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    final config = _service.configAtual;

    final List<ItemDoseDia> pendentes = disparo == null
        ? const <ItemDoseDia>[]
        : disparo.itens
            .where((i) => !i.isTomada && !i.isPulada && !i.silenciada)
            .toList();
    final multiplos = pendentes.length > 1;

    final String horarioTexto = disparo == null
        ? '--:--'
        : '${disparo.horario.hour.toString().padLeft(2, '0')}:'
            '${disparo.horario.minute.toString().padLeft(2, '0')}';

    final String statusSom;
    final IconData iconeSom;
    if (!config.habilitado) {
      statusSom = 'Alarme silencioso (apenas visual)';
      iconeSom = Icons.volume_off_outlined;
    } else if (_somTocando) {
      statusSom = 'Tocando som suave';
      iconeSom = Icons.volume_up_outlined;
    } else {
      statusSom = 'Som em pausa — toca novamente em até 5 min';
      iconeSom = Icons.notifications_paused_outlined;
    }

    return PopScope(
      canPop: false,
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
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Hora do seu medicamento',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    horarioTexto,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.neutroFundo,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(iconeSom, size: 16, color: colors.neutroTexto),
                          const SizedBox(width: 6),
                          Text(
                            statusSom,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 12,
                              color: colors.neutroTexto,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (multiplos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Marque os remédios que você vai tomar agora:',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  for (final item in pendentes)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: multiplos
                          ? CheckboxListTile(
                              value: _selecionados.contains(item.medicamento.id),
                              secondary: Icon(item.medicamento.forma.icon),
                              title: Text(
                                item.medicamento.nome,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: _subtituloItem(item.medicamento),
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selecionados.add(item.medicamento.id);
                                  } else {
                                    _selecionados.remove(item.medicamento.id);
                                  }
                                });
                              },
                            )
                          : ListTile(
                              leading: Icon(item.medicamento.forma.icon),
                              title: Text(
                                item.medicamento.nome,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: _subtituloItem(item.medicamento),
                            ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      key: const Key('btn_tomei_alarme'),
                      onPressed: _aoTocarTomei,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text(
                        'Tomei',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildAdiarButton(context),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: TextButton.icon(
                      key: const Key('btn_pular_alarme'),
                      onPressed: () => _executarAcao(_service.pulada),
                      icon: const Icon(Icons.pause_circle_outline),
                      label: const Text('Pular por agora'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sem pressa — esta dose continua aqui quando você puder.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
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

  Widget? _subtituloItem(Medicamento med) {
    final partes = [
      if (med.descricaoDose.isNotEmpty) med.descricaoDose,
      if (med.estimulante) 'Estimulante',
    ];
    if (partes.isEmpty) return null;
    return Text(partes.join(' • '));
  }

  Widget _buildAdiarButton(BuildContext context) {
    final config = _service.configAtual;
    final minutosAdiamento = config.minutosAdiamento;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              key: const Key('btn_adiar_alarme'),
              onPressed: () =>
                  _executarAcao(() => _service.adiado(minutos: minutosAdiamento)),
              icon: const Icon(Icons.snooze),
              label: Text('Adiar $minutosAdiamento min'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<int>(
          key: const Key('btn_opcoes_adiar'),
          tooltip: 'Outro tempo de adiamento',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.more_horiz),
          onSelected: (minutos) =>
              _executarAcao(() => _service.adiado(minutos: minutos)),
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
