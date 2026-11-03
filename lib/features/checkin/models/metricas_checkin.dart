class NivelMetrica {
  final int valor;
  final String label;
  final String emoji;

  const NivelMetrica({
    required this.valor,
    required this.label,
    required this.emoji,
  });
}

class MetricasCheckin {
  MetricasCheckin._();

  static const List<NivelMetrica> humor = [
    NivelMetrica(valor: 1, label: 'Péssimo', emoji: '😭'),
    NivelMetrica(valor: 2, label: 'Mal', emoji: '🙁'),
    NivelMetrica(valor: 3, label: 'Neutro', emoji: '😐'),
    NivelMetrica(valor: 4, label: 'Bem', emoji: '🙂'),
    NivelMetrica(valor: 5, label: 'Ótimo', emoji: '😄'),
  ];

  static const List<NivelMetrica> ansiedade = [
    NivelMetrica(valor: 1, label: 'Nenhuma', emoji: '😌'),
    NivelMetrica(valor: 2, label: 'Leve', emoji: '😐'),
    NivelMetrica(valor: 3, label: 'Moderada', emoji: '😟'),
    NivelMetrica(valor: 4, label: 'Alta', emoji: '😰'),
    NivelMetrica(valor: 5, label: 'Extrema', emoji: '😫'),
  ];

  static const List<NivelMetrica> foco = [
    NivelMetrica(valor: 1, label: 'Disperso', emoji: '🌀'),
    NivelMetrica(valor: 2, label: 'Baixo', emoji: '🌫️'),
    NivelMetrica(valor: 3, label: 'Médio', emoji: '🎯'),
    NivelMetrica(valor: 4, label: 'Bom', emoji: '👓'),
    NivelMetrica(valor: 5, label: 'Focado', emoji: '💡'),
  ];

  static const List<NivelMetrica> energia = [
    NivelMetrica(valor: 1, label: 'Esgotado', emoji: '🪫'),
    NivelMetrica(valor: 2, label: 'Baixa', emoji: '🥱'),
    NivelMetrica(valor: 3, label: 'Normal', emoji: '⚡'),
    NivelMetrica(valor: 4, label: 'Disposto', emoji: '🔋'),
    NivelMetrica(valor: 5, label: 'Alta', emoji: '🚀'),
  ];

  static const List<NivelMetrica> sono = [
    NivelMetrica(valor: 1, label: 'Péssimo', emoji: '😴'),
    NivelMetrica(valor: 2, label: 'Ruim', emoji: '🛌'),
    NivelMetrica(valor: 3, label: 'Regular', emoji: '🥱'),
    NivelMetrica(valor: 4, label: 'Bom', emoji: '💤'),
    NivelMetrica(valor: 5, label: 'Reparador', emoji: '✨'),
  ];

  /// Efeitos colaterais comuns em tratamentos psiquiátricos/neurológicos (PRD Épico 3.2).
  static const List<String> efeitosColateraisComuns = [
    'Náusea',
    'Insônia',
    'Boca seca',
    'Palpitação',
    'Tontura',
    'Apatia',
    'Dor de cabeça',
    'Falta de apetite',
    'Sonolência',
  ];
}
