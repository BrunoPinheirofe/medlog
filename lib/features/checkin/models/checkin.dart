import 'package:equatable/equatable.dart';

import 'efeito_colateral.dart';

class Checkin extends Equatable {
  final String id;
  final String data; // YYYY-MM-DD
  final int? humor;
  final int? ansiedade;
  final int? foco;
  final int? energia;
  final int? qualidadeSono;
  final String? notas;
  final List<EfeitoColateral> efeitosColaterais;
  final int criadoEm;
  final int atualizadoEm;

  const Checkin({
    required this.id,
    required this.data,
    this.humor,
    this.ansiedade,
    this.foco,
    this.energia,
    this.qualidadeSono,
    this.notas,
    this.efeitosColaterais = const [],
    required this.criadoEm,
    required this.atualizadoEm,
  });

  /// Cria um check-in vazio inicial para uma determinada data.
  factory Checkin.vazio(String dataIso) {
    final agora = DateTime.now().millisecondsSinceEpoch;
    return Checkin(
      id: 'checkin_$dataIso',
      data: dataIso,
      efeitosColaterais: const [],
      criadoEm: agora,
      atualizadoEm: agora,
    );
  }

  /// Retorna verdadeiro se o usuário preencheu ao menos uma informação.
  bool get temAlgumRegistro =>
      humor != null ||
      ansiedade != null ||
      foco != null ||
      energia != null ||
      qualidadeSono != null ||
      (notas != null && notas!.trim().isNotEmpty) ||
      efeitosColaterais.isNotEmpty;

  Map<String, Object?> toRow() {
    return {
      'id': id,
      'data': data,
      'humor': humor,
      'ansiedade': ansiedade,
      'foco': foco,
      'energia': energia,
      'qualidade_sono': qualidadeSono,
      'notas': notas,
      'criado_em': criadoEm,
      'atualizado_em': atualizadoEm,
    };
  }

  factory Checkin.fromRow(
    Map<String, Object?> row, {
    List<EfeitoColateral> efeitos = const [],
  }) {
    return Checkin(
      id: row['id']! as String,
      data: row['data']! as String,
      humor: row['humor'] as int?,
      ansiedade: row['ansiedade'] as int?,
      foco: row['foco'] as int?,
      energia: row['energia'] as int?,
      qualidadeSono: row['qualidade_sono'] as int?,
      notas: row['notas'] as String?,
      efeitosColaterais: efeitos,
      criadoEm: row['criado_em']! as int,
      atualizadoEm: row['atualizado_em']! as int,
    );
  }

  Checkin copyWith({
    String? id,
    String? data,
    int? Function()? humor,
    int? Function()? ansiedade,
    int? Function()? foco,
    int? Function()? energia,
    int? Function()? qualidadeSono,
    String? Function()? notas,
    List<EfeitoColateral>? efeitosColaterais,
    int? criadoEm,
    int? atualizadoEm,
  }) {
    return Checkin(
      id: id ?? this.id,
      data: data ?? this.data,
      humor: humor != null ? humor() : this.humor,
      ansiedade: ansiedade != null ? ansiedade() : this.ansiedade,
      foco: foco != null ? foco() : this.foco,
      energia: energia != null ? energia() : this.energia,
      qualidadeSono: qualidadeSono != null ? qualidadeSono() : this.qualidadeSono,
      notas: notas != null ? notas() : this.notas,
      efeitosColaterais: efeitosColaterais ?? this.efeitosColaterais,
      criadoEm: criadoEm ?? this.criadoEm,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
    );
  }

  @override
  List<Object?> get props => [
        id,
        data,
        humor,
        ansiedade,
        foco,
        energia,
        qualidadeSono,
        notas,
        efeitosColaterais,
        criadoEm,
        atualizadoEm,
      ];
}
