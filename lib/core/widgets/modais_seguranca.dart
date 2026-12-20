import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Verifica se [agora] está igual ou após o [horarioCorte] no formato `HH:mm`.
bool horarioAposCorte(TimeOfDay agora, String horarioCorte) {
  final partes = horarioCorte.trim().split(':');
  if (partes.length != 2) return false;
  final horaCorte = int.tryParse(partes[0]);
  final minutoCorte = int.tryParse(partes[1]);
  if (horaCorte == null || minutoCorte == null) return false;
  final minutosAgora = agora.hour * 60 + agora.minute;
  final minutosCorte = horaCorte * 60 + minutoCorte;
  return minutosAgora >= minutosCorte;
}

/// Formata um [TimeOfDay] como `HH:mm`.
String formatarHoraMinuto(TimeOfDay hora) {
  final h = hora.hour.toString().padLeft(2, '0');
  final m = hora.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Formata um timestamp (ms) como `HH:mm` no fuso local.
String formatarTimestampHora(int timestampMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Modal vermelho de alto destaque para prevenir **dose dupla** (PRD 2.2).
/// Retorna `true` apenas se o usuário confirmar explicitamente.
Future<bool> confirmarDoseDupla(
  BuildContext context, {
  required String nomeMedicamento,
  required String horarioRegistrado,
}) async {
  final confirmado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _DialogoDoseDupla(
      nomeMedicamento: nomeMedicamento,
      horarioRegistrado: horarioRegistrado,
    ),
  );
  return confirmado ?? false;
}

class _DialogoDoseDupla extends StatefulWidget {
  const _DialogoDoseDupla({
    required this.nomeMedicamento,
    required this.horarioRegistrado,
  });

  final String nomeMedicamento;
  final String horarioRegistrado;

  @override
  State<_DialogoDoseDupla> createState() => _DialogoDoseDuplaState();
}

class _DialogoDoseDuplaState extends State<_DialogoDoseDupla> {
  bool _confirmacaoExplicita = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.medLogColors;

    return AlertDialog(
      key: const Key('modal_dose_dupla'),
      backgroundColor: colors.perigoFundo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.perigoBorda, width: 2),
      ),
      icon: Icon(
        Icons.warning_rounded,
        color: colors.perigoTexto,
        size: 40,
      ),
      title: Text(
        'Atenção: possível dose dupla',
        textAlign: TextAlign.center,
        style: theme.textTheme.titleLarge?.copyWith(
          color: colors.perigoTexto,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Você já registrou esta dose hoje às ${widget.horarioRegistrado}! Tem certeza?',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.perigoTexto,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.nomeMedicamento,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.perigoTexto.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            key: const Key('chk_confirmar_dose_dupla'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _confirmacaoExplicita,
            activeColor: colors.perigoTexto,
            checkColor: colors.perigoFundo,
            title: Text(
              'Confirmo que vou tomar outra dose',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.perigoTexto,
                fontWeight: FontWeight.w500,
              ),
            ),
            onChanged: (valor) {
              setState(() {
                _confirmacaoExplicita = valor ?? false;
              });
            },
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowButtonSpacing: 8,
      actions: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            key: const Key('btn_voltar_dose_dupla'),
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.colorScheme.onPrimary,
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Voltar e não registrar'),
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            key: const Key('btn_confirmar_dose_dupla'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.perigoTexto,
              side: BorderSide(
                color: _confirmacaoExplicita
                    ? colors.perigoTexto
                    : colors.perigoBorda.withValues(alpha: 0.5),
              ),
            ),
            onPressed: _confirmacaoExplicita
                ? () => Navigator.of(context).pop(true)
                : null,
            child: const Text('Sim, tenho certeza'),
          ),
        ),
      ],
    );
  }
}

/// Modal âmbar de alerta para **estimulante após horário de corte** (PRD 2.4).
/// Retorna `true` apenas se o usuário confirmar que deseja tomar mesmo assim.
Future<bool> confirmarEstimulanteNoite(
  BuildContext context, {
  required String nomeMedicamento,
  required String horarioCorte,
  required String horarioAtual,
}) async {
  final confirmado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final colors = dialogContext.medLogColors;

      return AlertDialog(
        key: const Key('modal_estimulante_noite'),
        backgroundColor: colors.atencaoFundo,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.atencaoBorda, width: 1.5),
        ),
        icon: Icon(
          Icons.bedtime_outlined,
          color: colors.atencaoTexto,
          size: 36,
        ),
        title: Text(
          'Remédio estimulante tarde da noite',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: colors.atencaoTexto,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tomar este medicamento agora pode atrapalhar seu sono. Tem certeza?',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.atencaoTexto,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '$nomeMedicamento • Agora: $horarioAtual (corte: $horarioCorte)',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.atencaoTexto.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowButtonSpacing: 8,
        actions: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              key: const Key('btn_voltar_estimulante'),
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Voltar'),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              key: const Key('btn_confirmar_estimulante'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.atencaoTexto,
                side: BorderSide(color: colors.atencaoBorda),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirmar mesmo assim'),
            ),
          ),
        ],
      );
    },
  );
  return confirmado ?? false;
}
