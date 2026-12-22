import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../sports/domain/sport_rules.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/domain/team.dart';
import '../data/game_repository.dart';
import '../domain/game.dart';

/// Lança os sets do vôlei e do tênis ou os quartos do basquete (quem marcou o
/// jogo).
/// Com [requireComplete], só salva a partida terminada (placar depois do
/// jogo); sem, salva período a período (placar ao vivo). Devolve os períodos
/// na visão de quem marcou, ou nulo se voltar.
Future<PeriodScores?> showSetsSheet(
  BuildContext context, {
  required Game game,
  required String myTeam,
  required String opponent,
  required bool requireComplete,
}) => showSetsEditor(
  context,
  modality: game.modality,
  bestOf: game.bestOf,
  format: game.matchFormat,
  initial: game.setScores,
  initialTieBreaks: game.tieBreaks,
  initialOutcome: (type: game.resultType, firstWon: game.hostWon),
  firstName: myTeam,
  secondName: opponent,
  requireComplete: requireComplete,
);

/// Lança os sets (vôlei, tênis) ou quartos (basquete) de uma partida da [modality]
/// (jogo do time ou jogo de campeonato): cada período é ([firstName],
/// [secondName]). Com [requireComplete], só devolve a partida terminada.
/// Nulo se voltar. [format], [initialTieBreaks] e [initialOutcome] (como
/// terminou): só no tênis.
Future<PeriodScores?> showSetsEditor(
  BuildContext context, {
  required Modality? modality,
  required int? bestOf,
  required List<(int, int)>? initial,
  required String firstName,
  required String secondName,
  required bool requireComplete,
  MatchFormat? format,
  List<int?>? initialTieBreaks,
  MatchOutcome? initialOutcome,
}) => showAppSheet<PeriodScores>(
  context,
  builder: (_) => _SetsSheet(
    modality: modality,
    bestOf: bestOf,
    format: format,
    initial: initial,
    initialTieBreaks: initialTieBreaks,
    initialOutcome: initialOutcome,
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
  required PeriodScores scores,
}) async {
  try {
    await ref.read(gameRepositoryProvider).setSets(game.id!, scores);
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
    required this.format,
    required this.initial,
    required this.initialTieBreaks,
    required this.initialOutcome,
    required this.myTeam,
    required this.opponent,
    required this.requireComplete,
  });

  final Modality? modality;
  final int? bestOf;
  final MatchFormat? format;
  final List<(int, int)>? initial;
  final List<int?>? initialTieBreaks;
  final MatchOutcome? initialOutcome;
  final String myTeam;
  final String opponent;
  final bool requireComplete;

  @override
  State<_SetsSheet> createState() => _SetsSheetState();
}

class _SetsSheetState extends State<_SetsSheet> {
  late final SportRules _rules = rulesForModality(widget.modality);

  /// Vôlei: sets; basquete: quartos; tênis: games (um dos três existe).
  late final SetRules? _sets = _rules.sets;
  late final QuarterRules? _quarters = _rules.quarters;
  late final GameSetRules? _games = _rules.games;
  late final MatchFormat _format =
      widget.format ?? _games?.defaultFormat ?? MatchFormat.superTieBreak;
  late final Modality? _modality = widget.modality;
  late final int _bestOf =
      widget.bestOf ?? _sets?.defaultBestOf[_modality] ?? 5;

  /// Um par de campos por período (time, adversário).
  late final List<(TextEditingController, TextEditingController)> _rows = [
    for (final (a, b) in widget.initial ?? const <(int, int)>[])
      (TextEditingController(text: '$a'), TextEditingController(text: '$b')),
  ];

  /// Tênis: os pontos de quem perdeu o tie-break, um campo por período.
  late final List<TextEditingController> _tieBreaks = [
    for (var i = 0; i < _rows.length; i++)
      TextEditingController(
        text: '${tieBreakOf(widget.initialTieBreaks, i) ?? ''}',
      ),
  ];

  /// Tênis: como terminou e, no W.O. e na desistência, se [_SetsSheet.myTeam]
  /// venceu.
  late ResultType _type = widget.initialOutcome?.type ?? ResultType.normal;
  late bool? _firstWon = widget.initialOutcome?.firstWon;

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
    for (final points in _tieBreaks) {
      points.dispose();
    }
    super.dispose();
  }

  void _addRow() => setState(() {
    // Antes de _rows: a lista nasce do tamanho dela.
    _tieBreaks.add(TextEditingController());
    _rows.add((TextEditingController(), TextEditingController()));
    _error = null;
  });

  void _removeRow() => setState(() {
    final (a, b) = _rows.removeLast();
    a.dispose();
    b.dispose();
    _tieBreaks.removeLast().dispose();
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
    if (_games case final games?) return games.nameFor(_format, index + 1);
    final names = _rules.periods.names;
    return index < names.length ? names[index] : '${index + 1}º set';
  }

  /// Se o período [index] foi ao tie-break (tênis): aí pede os pontos.
  bool _wentToTieBreak(int index) {
    final games = _games;
    if (games == null || _format.isSuperTieBreak(index + 1)) return false;
    final mine = int.tryParse(_rows[index].$1.text);
    final theirs = int.tryParse(_rows[index].$2.text);
    return mine != null &&
        theirs != null &&
        games.wentToTieBreak(mine, theirs, _format.gamesPerSet);
  }

  /// Se dá para lançar mais um período: no tênis, enquanto não há vencedor; no vôlei, até o melhor de; no
  /// basquete, os quartos do tempo normal e, empatado, a prorrogação.
  bool get _canAdd {
    if (_quarters case final quarters?) {
      if (_rows.length < quarters.regularFor(_modality)) return true;
      final rows = _read();
      return rows != null && quarters.needsOvertime(rows, modality: _modality);
    }
    if (_games case final games?) {
      final rows = _read();
      final over =
          rows != null && games.matchResult(rows, format: _format) != null;
      return _rows.length < _format.bestOf && !over;
    }
    return _rows.length < _bestOf;
  }

  String get _addLabel {
    if (_quarters case final quarters?) {
      final regular = quarters.regularFor(_modality);
      if (_rows.length >= regular) return 'Adicionar prorrogação';
      return regular == 1 ? 'Adicionar período' : 'Adicionar quarto';
    }
    if (_games != null && _format.isSuperTieBreak(_rows.length + 1)) {
      return 'Adicionar super tie-break';
    }
    return 'Adicionar set';
  }

  /// Tênis: W.O. ou desistência, com quem venceu.
  void _submitOutcome(GameSetRules games) {
    var rows = const <(int, int)>[];
    if (_type == ResultType.retirement) {
      // Parou antes do set começar: a última linha fica em branco.
      final last = _rows.last;
      if (last.$1.text.isEmpty && last.$2.text.isEmpty) {
        if (_rows.length > 1) {
          _removeRow();
          return _submitOutcome(games);
        }
      } else {
        final read = _read();
        final problem = read == null
            ? 'Preencha os games de cada set.'
            : games.retirementProblem(read, format: _format);
        if (problem != null) {
          setState(() => _error = problem);
          return;
        }
        rows = read!;
      }
    }
    if (_firstWon == null) {
      setState(() => _error = 'Escolha quem venceu.');
      return;
    }
    Navigator.of(context).pop((
      sets: rows,
      tieBreaks: _typedTieBreaks(games, rows),
      outcome: (type: _type, firstWon: _firstWon),
    ));
  }

  List<int?>? _typedTieBreaks(GameSetRules games, List<(int, int)> rows) =>
      games.tieBreaksFor(rows, [
        for (final points in _tieBreaks) int.tryParse(points.text),
      ], format: _format);

  void _submit() {
    if (_games case final games? when _type != ResultType.normal) {
      _submitOutcome(games);
      return;
    }
    final rows = _read();
    if (rows == null) {
      setState(
        () => _error = _quarters != null
            ? 'Preencha os pontos de cada período.'
            : _games != null
            ? 'Preencha os games de cada set.'
            : 'Preencha os pontos de cada set.',
      );
      return;
    }
    if (_games case final games?) {
      final problem = games.problem(
        rows,
        format: _format,
        requireComplete: widget.requireComplete,
      );
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
      Navigator.of(context).pop((
        sets: rows,
        tieBreaks: _typedTieBreaks(games, rows),
        outcome: (type: ResultType.normal, firstWon: null),
      ));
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
      Navigator.of(context).pop((sets: rows, tieBreaks: null, outcome: null));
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
    Navigator.of(context).pop((sets: rows, tieBreaks: null, outcome: null));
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
        null when _games != null => '${_format.description}.',
        null =>
          'Melhor de $_bestOf: vence quem fechar '
              '${_sets!.setsToWin(_bestOf)} sets.',
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_games != null) ...[
            SegmentedButton<ResultType>(
              segments: const [
                ButtonSegment(value: ResultType.normal, label: Text('Normal')),
                ButtonSegment(value: ResultType.walkover, label: Text('W.O.')),
                ButtonSegment(
                  value: ResultType.retirement,
                  label: Text('Desistência', maxLines: 1),
                ),
              ],
              selected: {_type},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => setState(() {
                _type = selection.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 12),
            if (_type != ResultType.normal) ...[
              DropdownButtonFormField<bool>(
                initialValue: _firstWon,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Quem venceu',
                  helperText: _type == ResultType.walkover
                      ? 'Na classificação, conta como '
                            '${_format.gamesPerSet}/${_format.gamesPerSet ~/ 2} '
                            'em cada set'
                      : 'Lance os games até a parada. O vencedor leva os que '
                            'faltavam',
                  helperMaxLines: 2,
                ),
                items: [
                  for (final (won, name) in [
                    (true, widget.myTeam),
                    (false, widget.opponent),
                  ])
                    DropdownMenuItem(
                      value: won,
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (won) => setState(() {
                  _firstWon = won;
                  _error = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
          ],
          // No W.O. ninguém jogou: sem sets.
          if (_type != ResultType.walkover) ...[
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
              if (_wentToTieBreak(index))
                TextField(
                  controller: _tieBreaks[index],
                  decoration: const InputDecoration(
                    labelText: 'Pontos de quem perdeu o tie-break',
                    helperText: 'Opcional: no 7-6(5), é o 5',
                    counterText: '',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 2,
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
          ],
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

/// Tênis: "Super tie-break · sem vantagem"; nulo nos outros esportes.
String? matchFormatLabel(Game game) => switch (game.rules.games) {
  final games? => [
    (game.matchFormat ?? games.defaultFormat).label,
    if (game.noAd) 'sem vantagem',
  ].join(' · '),
  null => null,
};

/// Placar ao vivo por período: no vôlei e no tênis, o placar em sets e os sets já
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
      scores: sets,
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
      if (rules.games case final games?) {
        return games.nameFor(
          game.matchFormat ?? games.defaultFormat,
          index + 1,
        );
      }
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
              '${name(index)}: $a × $b'
              '${switch (tieBreakOf(game.tieBreaks, index)) {
                final points? => ' ($points)',
                null => '',
              }}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
        ],
        // Tênis: W.O. ou desistência.
        if (game.outcomeLabelFor(viewer) case final outcome?) ...[
          const SizedBox(height: 8),
          Text(
            outcome,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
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
