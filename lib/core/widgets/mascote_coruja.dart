import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Controlador global simples para ligar/desligar a corujinha mascote.
/// Segue o mesmo padrão de [ThemeModeController].
class MascoteController {
  MascoteController._();

  static final ValueNotifier<bool> habilitado = ValueNotifier<bool>(true);
}

/// Humor visual da corujinha mascote.
enum HumorMascote { idle, blink, happy }

/// Caminhos dos sprites transparentes da corujinha nova do MedLog.
abstract final class MascoteAssets {
  static const String idle = 'assets/mascote/mascote_idle.png';
  static const String blink = 'assets/mascote/mascote_blink.png';
  static const String happy = 'assets/mascote/mascote_happy.png';
}

/// Widget reutilizável da corujinha mascote animada 100% offline.
///
/// Usa animação nativa do Flutter ([AnimationController]) sobre os 3 sprites
/// transparentes em `assets/mascote/`:
/// - leve respiração/flutuação contínua (*idle*);
/// - piscada suave periódica (`idle` ↔ `blink`);
/// - reação feliz ao toque (`happy` + pulinho).
///
/// Respeita automaticamente `MediaQuery.disableAnimations` para acessibilidade.
class MascoteCoruja extends StatefulWidget {
  const MascoteCoruja({
    super.key,
    this.tamanho = 96,
    this.humor = HumorMascote.idle,
    this.animar = true,
    this.permitirToque = true,
    this.semanticLabel = 'Corujinha do MedLog',
    this.onTap,
  });

  final double tamanho;
  final HumorMascote humor;
  final bool animar;
  final bool permitirToque;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  State<MascoteCoruja> createState() => _MascoteCorujaState();
}

class _MascoteCorujaState extends State<MascoteCoruja>
    with TickerProviderStateMixin {
  late final AnimationController _floatController;
  late final AnimationController _hopController;
  late final Animation<double> _floatOffset;
  late final Animation<double> _floatScale;
  late final Animation<double> _hopOffset;

  Timer? _blinkTimer;
  Timer? _blinkResetTimer;
  Timer? _happyTimer;
  bool _piscando = false;
  bool _felizPorToque = false;
  bool _animacaoAtiva = false;

  @override
  void initState() {
    super.initState();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _floatOffset = Tween<double>(begin: 0, end: -6).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
    _floatScale = Tween<double>(begin: 0.985, end: 1.015).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    _hopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _hopOffset = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: -14)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -14, end: 0)
            .chain(CurveTween(curve: Curves.bounceOut)),
        weight: 55,
      ),
    ]).animate(_hopController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _atualizarEstadoAnimacao();
  }

  @override
  void didUpdateWidget(covariant MascoteCoruja oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animar != widget.animar || oldWidget.humor != widget.humor) {
      _atualizarEstadoAnimacao();
      if (widget.humor == HumorMascote.happy &&
          oldWidget.humor != HumorMascote.happy &&
          _animacaoAtiva) {
        _hopController.forward(from: 0);
      }
    }
  }

  void _atualizarEstadoAnimacao() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final deveAnimar = widget.animar && !reduceMotion;

    if (deveAnimar == _animacaoAtiva) return;
    _animacaoAtiva = deveAnimar;

    if (_animacaoAtiva) {
      _floatController.repeat(reverse: true);
      _agendarProximaPiscada();
    } else {
      _floatController.stop();
      _floatController.value = 0;
      _blinkTimer?.cancel();
      _blinkResetTimer?.cancel();
      _piscando = false;
    }
  }

  void _agendarProximaPiscada() {
    _blinkTimer?.cancel();
    if (!_animacaoAtiva) return;

    _blinkTimer = Timer(const Duration(milliseconds: 3600), () {
      if (!mounted || !_animacaoAtiva) return;
      if (widget.humor == HumorMascote.idle && !_felizPorToque) {
        setState(() => _piscando = true);
        _blinkResetTimer?.cancel();
        _blinkResetTimer = Timer(const Duration(milliseconds: 170), () {
          if (!mounted) return;
          setState(() => _piscando = false);
        });
      }
      _agendarProximaPiscada();
    });
  }

  void _aoTocar() {
    if (!widget.permitirToque) return;
    widget.onTap?.call();

    if (_animacaoAtiva) {
      _hopController.forward(from: 0);
    }
    setState(() => _felizPorToque = true);
    _happyTimer?.cancel();
    _happyTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _felizPorToque = false);
    });
  }

  String get _assetAtual {
    if (_felizPorToque || widget.humor == HumorMascote.happy) {
      return MascoteAssets.happy;
    }
    if (_piscando || widget.humor == HumorMascote.blink) {
      return MascoteAssets.blink;
    }
    return MascoteAssets.idle;
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blinkResetTimer?.cancel();
    _happyTimer?.cancel();
    _floatController.dispose();
    _hopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imagem = Image.asset(
      _assetAtual,
      width: widget.tamanho,
      height: widget.tamanho,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: widget.semanticLabel,
    );

    final animado = AnimatedBuilder(
      animation: Listenable.merge([_floatController, _hopController]),
      builder: (context, child) {
        final dy = _animacaoAtiva ? _floatOffset.value + _hopOffset.value : 0.0;
        final scale = _animacaoAtiva ? _floatScale.value : 1.0;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(
            scale: scale,
            child: child,
          ),
        );
      },
      child: imagem,
    );

    if (!widget.permitirToque) {
      return animado;
    }

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _aoTocar,
        child: animado,
      ),
    );
  }
}

/// Camada discreta que faz a corujinha dar uma "espiadinha" periódica pela
/// borda inferior direita (ou esquerda), sem nunca bloquear toques na tela.
///
/// Use dentro de um [Stack] no [MainLayout]. Respeita [MascoteController.habilitado]
/// e `MediaQuery.disableAnimations`.
class MascoteEspiandoOverlay extends StatefulWidget {
  const MascoteEspiandoOverlay({
    super.key,
    this.visivel = true,
    this.tamanho = 76,
    this.margemInferior = 16,
  });

  /// Permite ocultar temporariamente em abas onde há um FAB no canto.
  final bool visivel;
  final double tamanho;
  final double margemInferior;

  @override
  State<MascoteEspiandoOverlay> createState() => _MascoteEspiandoOverlayState();
}

class _MascoteEspiandoOverlayState extends State<MascoteEspiandoOverlay> {
  Timer? _cicloTimer;
  Timer? _esconderTimer;
  bool _espiando = false;
  bool _ladoEsquerdo = false;
  bool _feliz = false;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _agendarProximaEspiada(inicial: true);
  }

  @override
  void didUpdateWidget(covariant MascoteEspiandoOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visivel && _espiando) {
      setState(() {
        _espiando = false;
        _feliz = false;
      });
    }
  }

  void _agendarProximaEspiada({bool inicial = false}) {
    _cicloTimer?.cancel();
    final delay = inicial
        ? const Duration(seconds: 6)
        : Duration(seconds: 18 + _rng.nextInt(12));

    _cicloTimer = Timer(delay, () {
      if (!mounted) return;
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion || !widget.visivel || !MascoteController.habilitado.value) {
        _agendarProximaEspiada();
        return;
      }

      setState(() {
        _ladoEsquerdo = _rng.nextBool();
        _espiando = true;
        _feliz = false;
      });

      _esconderTimer?.cancel();
      _esconderTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted) return;
        setState(() {
          _espiando = false;
          _feliz = false;
        });
        _agendarProximaEspiada();
      });
    });
  }

  @override
  void dispose() {
    _cicloTimer?.cancel();
    _esconderTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: MascoteController.habilitado,
      builder: (context, habilitado, _) {
        if (!habilitado || !widget.visivel) {
          return const SizedBox.shrink();
        }

        return Positioned(
          left: _ladoEsquerdo ? 8 : null,
          right: _ladoEsquerdo ? null : 8,
          bottom: widget.margemInferior,
          child: IgnorePointer(
            ignoring: !_espiando,
            child: AnimatedSlide(
              offset: Offset(
                _espiando ? 0 : (_ladoEsquerdo ? -1.4 : 1.4),
                0,
              ),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutBack,
              child: MascoteCoruja(
                key: const Key('mascote_espiando'),
                tamanho: widget.tamanho,
                humor: _feliz ? HumorMascote.happy : HumorMascote.idle,
                semanticLabel: 'Corujinha do MedLog espiando',
                onTap: () {
                  setState(() => _feliz = true);
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
