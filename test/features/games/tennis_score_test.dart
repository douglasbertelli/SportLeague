import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/games/domain/game.dart';
import 'package:sport_league/features/games/presentation/game_card.dart';
import 'package:sport_league/features/games/presentation/sets_sheet.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Etapa 3 da Fase 4: placar do tênis set a set, em games.
void main() {
  Game game({
    MatchFormat? format,
    bool noAd = false,
    Object? sets,
    Object? tieBreaks,
    int? mine,
    int? theirs,
  }) => Game.fromMap({
    'id': 'g',
    'team_id': 'host',
    'opponent': 'Rival',
    'opponent_team_id': 'rival',
    'scheduled_at': '2026-12-20T20:00:00Z',
    'modality': 'tennis_singles',
    'match_format': format?.key,
    'no_ad': noAd,
    'set_scores': sets,
    'tie_breaks': tieBreaks,
    'team_score': mine,
    'opponent_score': theirs,
  });

  const twoSets = [
    [7, 6],
    [6, 3],
  ];

  group('jogo', () {
    test('lê o formato, o no-ad e os tie-breaks e grava de volta', () {
      final g = game(
        format: MatchFormat.shortSets,
        noAd: true,
        sets: twoSets,
        tieBreaks: [5, null],
      );
      expect((g.matchFormat, g.noAd), (MatchFormat.shortSets, true));
      expect(g.tieBreaks, [5, null]);
      expect(g.toMap(), containsPair('match_format', 'short_sets'));
      expect(g.toMap(), containsPair('no_ad', true));
      expect(g.toMap(), containsPair('best_of', null));
    });

    test('os pontos do tie-break valem dos dois lados', () {
      final g = game(sets: twoSets, tieBreaks: [5, null]);
      expect(g.setsLabelFor('host'), '7-6(5), 6-3');
      expect(g.setsLabelFor('rival'), '6-7(5), 3-6');
      expect(game(sets: twoSets).setsLabelFor('host'), '7-6, 6-3');
    });

    test('tie-breaks com formato inesperado ficam de fora', () {
      expect(parseTieBreaks(null), isNull);
      expect(parseTieBreaks('x'), isNull);
      expect(parseTieBreaks(['5']), isNull);
    });

    test('nome do formato', () {
      expect(matchFormatLabel(game()), 'Super tie-break');
      expect(
        matchFormatLabel(game(format: MatchFormat.fullSets, noAd: true)),
        '3 sets · sem vantagem',
      );
    });
  });

  group('o que impede salvar', () {
    final rules = tennisRules.games!;
    String? problem(
      List<(int, int)> sets, {
      MatchFormat format = MatchFormat.superTieBreak,
      bool complete = true,
    }) => rules.problem(sets, format: format, requireComplete: complete);

    test('partida válida', () {
      expect(problem([(7, 6), (6, 3)]), isNull);
      expect(problem([(6, 4), (3, 6), (10, 8)]), isNull);
      expect(problem([(6, 4)], complete: false), isNull);
      expect(problem([(6, 4)], format: MatchFormat.singleSet), isNull);
    });

    test('cada erro com a sua mensagem', () {
      expect(problem([(6, 5)]), startsWith('1º set: vence quem fizer 6 games'));
      expect(
        problem([(4, 3)], format: MatchFormat.shortSets),
        contains('5x3, ou 5x4 no tie-break'),
      );
      expect(
        problem([(6, 4), (4, 6), (7, 5)]),
        contains('super tie-break vai até 10'),
      );
      expect(problem([(6, 4), (6, 4), (10, 8)]), startsWith('Tem set a mais'));
      expect(problem([(6, 4)]), contains('precisa vencer 2 sets'));
    });

    test('guarda só os pontos de set que foi ao tie-break', () {
      const format = MatchFormat.superTieBreak;
      expect(
        rules.tieBreaksFor(
          [(7, 6), (4, 6), (10, 8)],
          [5, 3, 8],
          format: format,
        ),
        [5, null, null],
      );
      expect(rules.tieBreaksFor([(6, 4)], [5], format: format), isNull);
    });
  });

  group('tela dos sets', () {
    const tieBreakLabel = 'Pontos de quem perdeu o tie-break';

    Future<PeriodScores?> open(
      WidgetTester tester,
      Game g, {
      bool complete = true,
      List<(String, String)> typed = const [],
      String? tieBreak,
    }) async {
      PeriodScores? result;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await showSetsSheet(
                  context,
                  game: g,
                  myTeam: 'Nós',
                  opponent: 'Rival',
                  requireComplete: complete,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      for (final (index, (mine, theirs)) in typed.indexed) {
        if (index > 0) {
          final add = find.textContaining('Adicionar');
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
        }
        await tester.enterText(
          find.widgetWithText(TextField, 'Nós').last,
          mine,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Rival').last,
          theirs,
        );
        await tester.pumpAndSettle();
      }
      if (tieBreak != null) {
        await tester.enterText(
          find.widgetWithText(TextField, tieBreakLabel),
          tieBreak,
        );
      }
      final save = find.text('Salvar placar');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('salva os sets com os pontos do tie-break', (tester) async {
      final result = await open(
        tester,
        game(),
        typed: [('7', '6'), ('6', '3')],
        tieBreak: '5',
      );
      expect(result?.sets, [(7, 6), (6, 3)]);
      expect(result?.tieBreaks, [5, null]);
    });

    testWidgets('os pontos do tie-break são opcionais', (tester) async {
      final result = await open(
        tester,
        game(),
        typed: [('7', '6'), ('6', '3')],
      );
      expect(result?.sets, [(7, 6), (6, 3)]);
      expect(result?.tieBreaks, isNull);
    });

    testWidgets('um set para cada: oferece o super tie-break', (tester) async {
      final result = await open(
        tester,
        game(),
        typed: [('6', '4'), ('3', '6'), ('10', '8')],
      );
      expect(result?.sets, [(6, 4), (3, 6), (10, 8)]);
    });

    testWidgets('ao vivo salva set a set; no fim, exige o vencedor', (
      tester,
    ) async {
      final live = await open(
        tester,
        game(),
        complete: false,
        typed: [('6', '4')],
      );
      expect(live?.sets, [(6, 4)]);
      final end = await open(tester, game(), typed: [('6', '4')]);
      expect(end, isNull);
      expect(find.textContaining('precisa vencer 2 sets'), findsOne);
    });

    testWidgets('com vencedor, não oferece outro set; mostra o que já tinha', (
      tester,
    ) async {
      final result = await open(
        tester,
        game(sets: twoSets, tieBreaks: [5, null]),
      );
      expect(result?.tieBreaks, [5, null]);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Adicionar'), findsNothing);
      expect(find.widgetWithText(TextField, tieBreakLabel), findsOne);
      expect(find.text('5'), findsOne);
    });
  });

  testWidgets('ao vivo mostra os sets, o tie-break e o super tie-break', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: LiveSetsScore(
              team: const Team(id: 'host', ownerId: 'o', name: 'Nós'),
              game: game(
                sets: [
                  [7, 6],
                  [3, 6],
                  [10, 8],
                ],
                tieBreaks: [5, null, null],
                mine: 2,
                theirs: 1,
              ),
              canEdit: true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('2 × 1'), findsOne);
    expect(find.text('1º set: 7 × 6 (5)'), findsOne);
    expect(find.text('Super tie-break: 10 × 8'), findsOne);
    expect(find.text('Lançar ou corrigir set'), findsOne);
  });

  testWidgets('tags do cartão', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PeriodScoreTags(
            scores: [(7, 6), (3, 6), (10, 8)],
            modality: Modality.tennisSingles,
            tieBreaks: [5, null, null],
          ),
        ),
      ),
    );
    expect(find.text('S1 7-6(5)', findRichText: true), findsOne);
    expect(find.text('Super 10-8', findRichText: true), findsOne);
  });
}
