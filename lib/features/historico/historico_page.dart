import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../checkin/models/checkin.dart';
import '../checkin/models/metricas_checkin.dart';
import '../checkin/repositories/checkin_repository.dart';
import '../checkin/repositories/checkin_repository_sqflite.dart';
import '../doses/models/registro_dose.dart';

enum FiltroHistorico { todos, doses, checkin }

/// Item consolidado de um dia na linha do tempo simples do MVP.
class DiaHistorico {
  DiaHistorico({
    required this.dataIso,
    required this.data,
    required this.registrosDose,
    this.checkin,
  });

  final String dataIso;
  final DateTime data;
  final List<RegistroDose> registrosDose;
  final Checkin? checkin;

  int get totalTomadas =>
      registrosDose.where((r) => r.status == StatusDose.tomada).length;

  int get totalPuladas =>
      registrosDose.where((r) => r.status == StatusDose.pulada).length;

  bool get temDoses => registrosDose.isNotEmpty;
  bool get temCheckin => checkin != null && checkin!.temAlgumRegistro;
}

/// Linha do tempo cronológica simples (PRD Seção 3.4), sem gráficos complexos.
class HistoricoPage extends StatefulWidget {
  const HistoricoPage({
    super.key,
    this.databaseProvider,
    this.checkinRepository,
  });

  final Future<Database> Function()? databaseProvider;
  final CheckinRepository? checkinRepository;

  @override
  State<HistoricoPage> createState() => _HistoricoPageState();
}

class _HistoricoPageState extends State<HistoricoPage> {
  FiltroHistorico _filtro = FiltroHistorico.todos;
  bool _carregando = true;
  String? _erro;
  List<DiaHistorico> _dias = const [];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final db = await (widget.databaseProvider ?? AppDatabase.database)();
      final hoje = DateTime.now();
      final inicio = DateTime(hoje.year, hoje.month, hoje.day - 60);
      final inicioIso = formatarDataIso(inicio);
      final fimIso = formatarDataIso(hoje);

      final doseRows = await db.query(
        'registros_dose',
        where: 'data >= ? AND data <= ?',
        whereArgs: [inicioIso, fimIso],
        orderBy: 'data DESC, horario ASC',
      );
      final dosesPorData = <String, List<RegistroDose>>{};
      for (final row in doseRows) {
        final registro = RegistroDose.fromRow(row);
        (dosesPorData[registro.data] ??= []).add(registro);
      }

      final checkinRepo = widget.checkinRepository ?? CheckinRepositorySqflite(
        databaseProvider: widget.databaseProvider,
      );
      final checkins = await checkinRepo.getPeriodo(inicioIso, fimIso);
      final checkinsPorData = {for (final c in checkins) c.data: c};

      final todasDatas = <String>{
        ...dosesPorData.keys,
        ...checkinsPorData.keys,
      }.toList()
        ..sort((a, b) => b.compareTo(a));

      final dias = <DiaHistorico>[];
      for (final dataIso in todasDatas) {
        final partes = dataIso.split('-');
        final dt = DateTime(
          int.parse(partes[0]),
          int.parse(partes[1]),
          int.parse(partes[2]),
        );
        final item = DiaHistorico(
          dataIso: dataIso,
          data: dt,
          registrosDose: dosesPorData[dataIso] ?? const [],
          checkin: checkinsPorData[dataIso],
        );
        if (item.temDoses || item.temCheckin) {
          dias.add(item);
        }
      }

      if (!mounted) return;
      setState(() {
        _dias = dias;
        _carregando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erro = 'Não foi possível carregar o histórico agora.';
        _carregando = false;
      });
    }
  }

  List<DiaHistorico> get _diasFiltrados {
    return switch (_filtro) {
      FiltroHistorico.todos => _dias,
      FiltroHistorico.doses => _dias.where((d) => d.temDoses).toList(),
      FiltroHistorico.checkin => _dias.where((d) => d.temCheckin).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtrados = _diasFiltrados;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<FiltroHistorico>(
              key: const Key('filtro_historico'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: FiltroHistorico.todos,
                  label: Text('Todos'),
                ),
                ButtonSegment(
                  value: FiltroHistorico.doses,
                  label: Text('Doses'),
                ),
                ButtonSegment(
                  value: FiltroHistorico.checkin,
                  label: Text('Check-in'),
                ),
              ],
              selected: {_filtro},
              onSelectionChanged: (nova) {
                if (nova.isNotEmpty) {
                  setState(() => _filtro = nova.first);
                }
              },
            ),
          ),
        ),
        Expanded(
          child: _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _erro!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _carregar,
                              child: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : filtrados.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history_outlined,
                                  size: 52,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Seu histórico aparece aqui conforme você registra doses e check-ins.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _carregar,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: filtrados.length,
                            itemBuilder: (context, index) {
                              return _CardDiaHistorico(dia: filtrados[index]);
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}

class _CardDiaHistorico extends StatelessWidget {
  const _CardDiaHistorico({required this.dia});

  final DiaHistorico dia;

  String _formatarTituloDia(DateTime data) {
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final ontem = hoje.subtract(const Duration(days: 1));
    final alvo = DateTime(data.year, data.month, data.day);
    if (alvo == hoje) return 'Hoje';
    if (alvo == ontem) return 'Ontem';
    const meses = [
      'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
      'jul', 'ago', 'set', 'out', 'nov', 'dez',
    ];
    final semana = switch (data.weekday) {
      DateTime.monday => 'Seg',
      DateTime.tuesday => 'Ter',
      DateTime.wednesday => 'Qua',
      DateTime.thursday => 'Qui',
      DateTime.friday => 'Sex',
      DateTime.saturday => 'Sáb',
      _ => 'Dom',
    };
    return '$semana, ${data.day} ${meses[data.month - 1]}';
  }

  String _resumoDoses() {
    final partes = <String>[];
    if (dia.totalTomadas > 0) {
      partes.add(
        dia.totalTomadas == 1
            ? '1 tomada'
            : '${dia.totalTomadas} tomadas',
      );
    }
    if (dia.totalPuladas > 0) {
      partes.add(
        dia.totalPuladas == 1
            ? '1 pulada'
            : '${dia.totalPuladas} puladas',
      );
    }
    return partes.join(' • ');
  }

  String? _emojiPara(List<NivelMetrica> niveis, int? valor) {
    if (valor == null) return null;
    for (final n in niveis) {
      if (n.valor == valor) return n.emoji;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;
    final checkin = dia.checkin;

    final indicadores = <String>[
      if (checkin?.humor != null)
        '${_emojiPara(MetricasCheckin.humor, checkin!.humor)} Humor',
      if (checkin?.ansiedade != null)
        '${_emojiPara(MetricasCheckin.ansiedade, checkin!.ansiedade)} Ansiedade',
      if (checkin?.foco != null)
        '${_emojiPara(MetricasCheckin.foco, checkin!.foco)} Foco',
      if (checkin?.energia != null)
        '${_emojiPara(MetricasCheckin.energia, checkin!.energia)} Energia',
      if (checkin?.qualidadeSono != null)
        '${_emojiPara(MetricasCheckin.sono, checkin!.qualidadeSono)} Sono',
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  _formatarTituloDia(dia.data),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  '${dia.data.day.toString().padLeft(2, '0')}/${dia.data.month.toString().padLeft(2, '0')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (dia.temDoses) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: dia.totalTomadas > 0
                      ? colors.sucessoFundo
                      : colors.neutroFundo,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      dia.totalTomadas > 0
                          ? Icons.check_circle_outline
                          : Icons.pause_circle_outline,
                      size: 16,
                      color: dia.totalTomadas > 0
                          ? colors.sucessoTexto
                          : colors.neutroTexto,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _resumoDoses(),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: dia.totalTomadas > 0
                            ? colors.sucessoTexto
                            : colors.neutroTexto,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (indicadores.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final ind in indicadores)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        ind,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (checkin != null && checkin.efeitosColaterais.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in checkin.efeitosColaterais)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.atencaoFundo,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${e.nome} (${e.intensidade.label})',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.atencaoTexto,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (checkin?.notas != null && checkin!.notas!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                checkin.notas!.trim(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
