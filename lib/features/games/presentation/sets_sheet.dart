import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../sports/domain/sport_rules.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/domain/team.dart';
import '../data/game_repository.dart';
import '../domain/game.dart';

/// Lança os sets do vôlei ou os quartos do basquete (quem marcou o jogo).
/// Com [requireComplete], só salva a partida terminada (placar depois do
/// jogo); sem, salva período a período (placar ao vivo). Devolve os períodos
/// na visão de quem marcou, ou nulo se voltar.
Future<List<(int, int)>?> showSetsSheet(
  BuildContext context, {
  required Game game,
  required String myTeam,
  required String opponent,
  required bool requireComplete,
}) => showSetsEditor(
  context,
  modality: game.modality,
  bestOf: game.bestOf,
  initial: game.setScores,
  firstName: myTeam,
  secondName: opponent,
  requireComplete: requireComplete,
);

/// Lança os sets (vôlei) ou quartos (basquete) de uma partida da [modality]
/// (jogo do time ou jogo de campeonato): cada período é ([firstName],
/// [secondName]). Com [requireComplete], só devolve a partida terminada.
/// Nulo se voltar.
Future<List<(int, int)>?> showSetsEditor(
  BuildContext context, {
  required Modality? modality,
  required int? bestOf,
  required List<(int, int)>? initial,
  required String firstName,
  required String secondName,
  required bool requireComplete,
}) => showAppSheet<List<(int, int)>>(
  context,
  builder: (_) => _SetsSheet(
    modality: modality,
    bestOf: bestOf,
    initial: initial,
    myTeam: firstName,
    opponent: secondName,
    requireComplete: requireComplete,
  ),
);

/// Salva os sets e atualiza as listas do time; mostra o erro se não der.
Future<bool> saveSets(
  BuildContext context,
  WidgetRef ref, {
  required Game game,
  required String teamId,
  required List<(int, int)> sets,
}) async {
  try {
    await ref.read(gameRepositoryProvider).setSets(game.id!, sets);
    ref
      ..invalidate(teamGamesProvider(teamId))
      ..invalidate(teamStatsProvider(teamId));
    return true;
  } catch (error) {
    if (context.mounted) {
      showErrorSnackBar(context, friendlyErrorMessage(error));
    }
    return false;
  }
}

class _SetsSheet extends StatefulWidget {
  const _SetsSheet({
    required this.modality,
    required this.bestOf,
    required this.initial,
    required this.myTeam,
    required this.opponent,
    required this.requireComplete,
  });

  final Modality? modality;
  final int? bestOf;
  final List<(int, int)>? initial;
  final String myTeam;
  final String opponent;
  final bool requireComplete;

  @override
  State<_SetsSheet> createState() => _SetsSheetState();
}

class _SetsSheetState extends State<_SetsSheet> {
  late final SportRules _rules = rulesForModality(widget.modality);

  /// Vôlei: sets; basquete: quartos (um dos dois existe).
  late final SetRules? _sets = _rules.sets;
  late final QuarterRules? _quarters = _rules.quarters;
  late final Modality? _modality = widget.modality;
  late final int _bestOf =
      widget.bestOf ?? _sets?.defaultBestOf[_modality] ?? 5;

  /// Um par de campos por período (time, adversário).
  late final List<(TextEditingController, TextEditingController)> _rows = [
    for (final (a, b) in widget.initial ?? const <(int, int)>[])
      (TextEditingController(text: '$a'), TextEditingController(text: '$b')),
  ];

  String? _error;

  @override
  void initState() {
    super.initState();
    if (_rows.isEmpty) _addRow();
  }

  @override
  void dispose() {
    for (final (a, b) in _rows) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  void _addRow() => setState(() {
    _rows.add((TextEditingController(), TextEditingController()));
    _error = null;
  });

  void _removeRow() => setState(() {
    final (a, b) = _rows.removeLast();
    a.dispose();
    b.dispose();
    _error = null;
  });

  /// Os períodos digitados; nulo se algum campo está vazio.
  List<(int, int)>? _read() {
    final rows = <(int, int)>[];
    for (final (a, b) in _rows) {
      final mine = int.tryParse(a.text);
      final theirs = int.tryParse(b.text);
      if (mine == null || theirs == null) return null;
      rows.add((mine, theirs));
    }
    return rows;
  }

  /// Nome do período [index] (0, 1…).
  String _name(int index) {
    if (_quarters case final quarters?) {
      return quarters.nameFor(_modality, index + 1);
    }
    final names = _rules.periods.names;
    return index < names.length ? names[index] : '${index + 1}º set';
  }

  /// Se dá para lançar mais um período: no vôlei, até o melhor de; no
  /// basquete, os quartos do tempo normal e, empatado, a prorrogação.
  bool get _canAdd {
    if (_quarters case final quarters?) {
      if (_rows.length < quarters.regularFor(_modality)) return true;
      final rows = _read();
      return rows != null && quarters.needsOvertime(rows, modality: _modality);
    }
    return _rows.length < _bestOf;
  }

  String get _addLabel {
    if (_quarters case final quarters?) {
      final regular = quarters.regularFor(_modality);
      if (_rows.length >= regular) return 'Adicionar prorrogação';
      return regular == 1 ? 'Adicionar período' : 'Adicionar quarto';
    }
    return 'Adicionar set';
  }

  void _submit() {
    final rows = _read();
    if (rows == null) {
      setState(
        () => _error = _quarters != null
            ? 'Preencha os pontos de cada período.'
            : 'Preencha os pontos de cada set.',
      );
      return;
    }
    if (_quarters case final quarters?) {
      if (quarters.progress(rows, modality: _modality) == null) {
        setState(() => _error = 'A prorrogação só vale depois de um empate.');
        return;
      }
      if (widget.requireComplete &&
          quarters.matchResult(rows, modality: _modality) == null) {
        final regular = quarters.regularFor(_modality);
        setState(
          () => _error = quarters.needsOvertime(rows, modality: _modality)
              ? 'O jogo está empatado: lance a prorrogação.'
              : 'A partida ainda não terminou: lance '
                    '${regular == 1 ? 'o período' : 'os $regular quartos'}.',
        );
        return;
      }
      Navigator.of(context).pop(rows);
      return;
    }
    final sets = _sets!;
    final result = sets.progress(rows, modality: _modality, bestOf: _bestOf);
    if (result == null) {
      setState(
        () => _error =
            'Algum set não terminou: cada set vai até '
            '${sets.targetFor(_modality, 1, _bestOf)} pontos (o '
            'tie-break, até ${sets.tieBreakPoints}), com '
            '${sets.minLead} de diferença.',
      );
      return;
    }
    if (widget.requireComplete && !sets.isOver(result, _bestOf)) {
      setState(
        () => _error =
            'A partida ainda não terminou: alguém precisa vencer '
            '${sets.setsToWin(_bestOf)} sets.',
      );
      return;
    }
    Navigator.of(context).pop(rows);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quarters = _quarters;

    Widget field(TextEditingController controller, String label) => Expanded(
      child: TextField(
        controller: controller,
        decoration: InputDecoration(labelText: label, counterText: ''),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleLarge,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        // Basquete: até 199 pontos num período.
        maxLength: quarters != null ? 3 : 2,
        onChanged: (_) => setState(() => _error = null),
      ),
    );

    return AppSheet(
      title: quarters != null ? 'Placar por quarto' : 'Placar em sets',
      message: switch (quarters) {
        final quarters? when quarters.regularFor(_modality) == 1 =>
          'Um período; o placar é a soma. Empatado, vai para a prorrogação.',
        final quarters? =>
          '${quarters.regularFor(_modality)} quartos; o placar é a soma. '
              'Empatado no fim, vai para a prorrogação.',
        null =>
          'Melhor de $_bestOf: vence quem fechar '
              '${_sets!.setsToWin(_bestOf)} sets.',
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (mine, theirs)) in _rows.indexed) ...[
            Text(_name(index), style: theme.textTheme.titleSmall),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                field(mine, widget.myTeam),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Text('×', style: theme.textTheme.titleLarge),
                ),
                field(theirs, widget.opponent),
              ],
            ),
            const SizedBox(height: 8),
          ],
          // Quebra a linha quando os dois botões não cabem ("Adicionar
          // prorrogação" e "Tirar o último" na tela estreita).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (_canAdd)
                TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add),
                  label: Text(_addLabel),
                ),
              if (_rows.length > 1)
                TextButton.icon(
                  onPressed: _removeRow,
                  icon: const Icon(Icons.remove),
                  label: const Text('Tirar o último'),
                ),
            ],
          ),
          if (_error case final error?)
            Text(
              error,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
      actions: [
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Salvar placar'),
        ),
        const SheetBackButton(),
      ],
    );
  }
}

/// Placar ao vivo por período: no vôlei, o placar em sets e os sets já
/// lançados; no basquete, a soma dos pontos e os quartos. Para quem marcou o
/// jogo, o botão de lançar o período que terminou.
class LiveSetsScore extends ConsumerStatefulWidget {
  const LiveSetsScore({
    super.key,
    required this.team,
    required this.game,
    required this.canEdit,
  });

  final Team team;
  final Game game;
  final bool canEdit;

  @override
  ConsumerState<LiveSetsScore> createState() => _LiveSetsScoreState();
}

class _LiveSetsScoreState extends ConsumerState<LiveSetsScore> {
  bool _saving = false;

  Future<void> _enter() async {
    final game = widget.game;
    final sets = await showSetsSheet(
      context,
      game: game,
      myTeam: widget.team.name,
      opponent: game.opponentNameFor(widget.team.id!),
      requireComplete: false,
    );
    if (sets == null || !mounted) return;
    setState(() => _saving = true);
    await saveSets(
      context,
      ref,
      game: game,
      teamId: widget.team.id!,
      sets: sets,
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final game = widget.game;
    final viewer = widget.team.id!;
    final (mine, theirs) = game.scoreFor(viewer) ?? (0, 0);
    final rows = game.setScoresFor(viewer) ?? const <(int, int)>[];
    final rules = game.rules;
    final quarters = rules.quarters;
    String name(int index) {
      if (quarters != null) return quarters.nameFor(game.modality, index + 1);
      final names = rules.periods.names;
      return index < names.length ? names[index] : '${index + 1}º set';
    }

    // Basquete empatado no fim do tempo normal: falta a prorrogação.
    final overtime =
        quarters != null &&
        quarters.needsOvertime(rows, modality: game.modality);
    final unit = quarters != null ? 'quarto' : 'set';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$mine × $theirs',
          textAlign: TextAlign.center,
          style: theme.textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          quarters != null ? 'pontos' : 'sets',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final (index, (a, b)) in rows.indexed)
            Text(
              '${name(index)}: $a × $b',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
        ],
        if (overtime) ...[
          const SizedBox(height: 8),
          Text(
            'Empatado: vai para a prorrogação.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (widget.canEdit) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            style: AppTheme.tonalButton(context),
            onPressed: _saving ? null : _enter,
            icon: const Icon(Icons.scoreboard_outlined),
            label: Text(
              overtime
                  ? 'Lançar prorrogação'
                  : rows.isEmpty
                  ? 'Lançar $unit'
                  : 'Lançar ou corrigir $unit',
            ),
          ),
        ],
      ],
    );
  }
}
