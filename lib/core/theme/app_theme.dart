import 'package:material_ui/material_ui.dart';

/// Controlador simples de tema em memória para alternar entre Sistema, Claro e Escuro.
/// Sem dependências externas; 100% offline.
class ThemeModeController {
  ThemeModeController._();

  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.system);
}

/// Tokens semânticos do MedLog para tema claro e escuro.
/// Garante que sucesso (verde suave), atenção (âmbar), perigo (vermelho)
/// e neutro/pulada (cinza) tenham contraste legível em ambos os modos.
@immutable
class MedLogColors extends ThemeExtension<MedLogColors> {
  const MedLogColors({
    required this.sucessoFundo,
    required this.sucessoTexto,
    required this.atencaoFundo,
    required this.atencaoTexto,
    required this.atencaoBorda,
    required this.perigoFundo,
    required this.perigoTexto,
    required this.perigoBorda,
    required this.neutroFundo,
    required this.neutroTexto,
  });

  final Color sucessoFundo;
  final Color sucessoTexto;
  final Color atencaoFundo;
  final Color atencaoTexto;
  final Color atencaoBorda;
  final Color perigoFundo;
  final Color perigoTexto;
  final Color perigoBorda;
  final Color neutroFundo;
  final Color neutroTexto;

  static const MedLogColors light = MedLogColors(
    sucessoFundo: Color(0xFFE7F5EC),
    sucessoTexto: Color(0xFF1B6B3A),
    atencaoFundo: Color(0xFFFFF4E0),
    atencaoTexto: Color(0xFF7A4B00),
    atencaoBorda: Color(0xFFE6B55C),
    perigoFundo: Color(0xFFFDECEC),
    perigoTexto: Color(0xFF9E1C1C),
    perigoBorda: Color(0xFFE59898),
    neutroFundo: Color(0xFFEEF0F3),
    neutroTexto: Color(0xFF53606B),
  );

  static const MedLogColors dark = MedLogColors(
    sucessoFundo: Color(0xFF173324),
    sucessoTexto: Color(0xFF8CE0A8),
    atencaoFundo: Color(0xFF3A2B12),
    atencaoTexto: Color(0xFFFFD080),
    atencaoBorda: Color(0xFF8C6623),
    perigoFundo: Color(0xFF3D1A1A),
    perigoTexto: Color(0xFFFF9B9B),
    perigoBorda: Color(0xFF8E3B3B),
    neutroFundo: Color(0xFF232A31),
    neutroTexto: Color(0xFFA7B4BF),
  );

  @override
  MedLogColors copyWith({
    Color? sucessoFundo,
    Color? sucessoTexto,
    Color? atencaoFundo,
    Color? atencaoTexto,
    Color? atencaoBorda,
    Color? perigoFundo,
    Color? perigoTexto,
    Color? perigoBorda,
    Color? neutroFundo,
    Color? neutroTexto,
  }) {
    return MedLogColors(
      sucessoFundo: sucessoFundo ?? this.sucessoFundo,
      sucessoTexto: sucessoTexto ?? this.sucessoTexto,
      atencaoFundo: atencaoFundo ?? this.atencaoFundo,
      atencaoTexto: atencaoTexto ?? this.atencaoTexto,
      atencaoBorda: atencaoBorda ?? this.atencaoBorda,
      perigoFundo: perigoFundo ?? this.perigoFundo,
      perigoTexto: perigoTexto ?? this.perigoTexto,
      perigoBorda: perigoBorda ?? this.perigoBorda,
      neutroFundo: neutroFundo ?? this.neutroFundo,
      neutroTexto: neutroTexto ?? this.neutroTexto,
    );
  }

  @override
  MedLogColors lerp(ThemeExtension<MedLogColors>? other, double t) {
    if (other is! MedLogColors) return this;
    return MedLogColors(
      sucessoFundo: Color.lerp(sucessoFundo, other.sucessoFundo, t)!,
      sucessoTexto: Color.lerp(sucessoTexto, other.sucessoTexto, t)!,
      atencaoFundo: Color.lerp(atencaoFundo, other.atencaoFundo, t)!,
      atencaoTexto: Color.lerp(atencaoTexto, other.atencaoTexto, t)!,
      atencaoBorda: Color.lerp(atencaoBorda, other.atencaoBorda, t)!,
      perigoFundo: Color.lerp(perigoFundo, other.perigoFundo, t)!,
      perigoTexto: Color.lerp(perigoTexto, other.perigoTexto, t)!,
      perigoBorda: Color.lerp(perigoBorda, other.perigoBorda, t)!,
      neutroFundo: Color.lerp(neutroFundo, other.neutroFundo, t)!,
      neutroTexto: Color.lerp(neutroTexto, other.neutroTexto, t)!,
    );
  }
}

extension MedLogColorsBuildContextX on BuildContext {
  MedLogColors get medLogColors {
    final theme = Theme.of(this);
    return theme.extension<MedLogColors>() ??
        (theme.brightness == Brightness.dark ? MedLogColors.dark : MedLogColors.light);
  }
}

/// Gerenciador de temas do aplicativo com paleta calma e alto contraste.
/// Usa a fonte nativa do sistema (evita declarar fonte ausente em assets).
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: Color(0xFF2F5D8A),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFD6E4F2),
      onPrimaryContainer: Color(0xFF102A43),
      secondary: Color(0xFF4F6B7C),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFDCE7EE),
      onSecondaryContainer: Color(0xFF1D3340),
      surface: Color(0xFFF7F8FA),
      onSurface: Color(0xFF182026),
      onSurfaceVariant: Color(0xFF53606B),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFFFFFFF),
      surfaceContainer: Color(0xFFF1F4F7),
      surfaceContainerHigh: Color(0xFFEBEEF2),
      surfaceContainerHighest: Color(0xFFE3E8EE),
      outline: Color(0xFF7B8794),
      outlineVariant: Color(0xFFD3DCE4),
      error: Color(0xFFB3261E),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFDECEC),
      onErrorContainer: Color(0xFF9E1C1C),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      extensions: const [MedLogColors.light],
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF7F8FA),
        foregroundColor: Color(0xFF182026),
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: Color(0xFF8AB4F8),
      onPrimary: Color(0xFF0A2540),
      primaryContainer: Color(0xFF1E3A5F),
      onPrimaryContainer: Color(0xFFD6E4F2),
      secondary: Color(0xFF9BB4C4),
      onSecondary: Color(0xFF162732),
      secondaryContainer: Color(0xFF283D4A),
      onSecondaryContainer: Color(0xFFDCE7EE),
      surface: Color(0xFF101418),
      onSurface: Color(0xFFE8EDF2),
      onSurfaceVariant: Color(0xFFA7B4BF),
      surfaceContainerLowest: Color(0xFF0C0F12),
      surfaceContainerLow: Color(0xFF181E24),
      surfaceContainer: Color(0xFF1D242C),
      surfaceContainerHigh: Color(0xFF232A33),
      surfaceContainerHighest: Color(0xFF2B343E),
      outline: Color(0xFF6B7987),
      outlineVariant: Color(0xFF333E4A),
      error: Color(0xFFFF9B9B),
      onError: Color(0xFF3D1A1A),
      errorContainer: Color(0xFF3D1A1A),
      onErrorContainer: Color(0xFFFFB4B4),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      extensions: const [MedLogColors.dark],
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF101418),
        foregroundColor: Color(0xFFE8EDF2),
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
    );
  }
}
