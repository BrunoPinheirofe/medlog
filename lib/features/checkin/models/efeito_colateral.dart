import 'package:equatable/equatable.dart';

enum IntensidadeEfeitoColateral {
  leve('Leve'),
  medio('Médio'),
  forte('Forte');

  const IntensidadeEfeitoColateral(this.label);
  final String label;

  static IntensidadeEfeitoColateral fromString(String valor) {
    return IntensidadeEfeitoColateral.values.firstWhere(
      (e) => e.name.toLowerCase() == valor.toLowerCase(),
      orElse: () => IntensidadeEfeitoColateral.leve,
    );
  }
}

class EfeitoColateral extends Equatable {
  final String id;
  final String checkinId;
  final String nome;
  final IntensidadeEfeitoColateral intensidade;

  const EfeitoColateral({
    required this.id,
    required this.checkinId,
    required this.nome,
    required this.intensidade,
  });

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'checkin_id': checkinId,
      'nome': nome,
      'intensidade': intensidade.name,
    };
  }

  factory EfeitoColateral.fromMap(Map<String, Object?> map) {
    return EfeitoColateral(
      id: map['id']! as String,
      checkinId: map['checkin_id']! as String,
      nome: map['nome']! as String,
      intensidade: IntensidadeEfeitoColateral.fromString(map['intensidade']! as String),
    );
  }

  EfeitoColateral copyWith({
    String? id,
    String? checkinId,
    String? nome,
    IntensidadeEfeitoColateral? intensidade,
  }) {
    return EfeitoColateral(
      id: id ?? this.id,
      checkinId: checkinId ?? this.checkinId,
      nome: nome ?? this.nome,
      intensidade: intensidade ?? this.intensidade,
    );
  }

  @override
  List<Object?> get props => [id, checkinId, nome, intensidade];
}
