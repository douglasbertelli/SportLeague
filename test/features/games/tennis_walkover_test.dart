import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/domain/championship_rules.dart';
import 'package:sport_league/features/games/domain/game.dart';
import 'package:sport_league/features/games/presentation/sets_sheet.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';

/// Etapa 4 da Fase 4: W.O. e desistência no tênis.
void main() {
  Game game({String? type, String? winner, Object? sets, String? modality}) =>
      Game.fromMap({
        'id': 'g',
        'team_id': 'host',
        'opponent': 'Rival',
        'opponent_team_id': 'rival',
        'scheduled_at': '2026-12-20T20:00:00Z',
        'modality': modality ?? 'tennis_singles',
        'result_type': ?type,
        'winner_side': winner,
        'set_scores': sets,
      });

  group('jogo', () {
    test('sem as colunas novas, terminou jogando', () {
      expect(game().resultType, ResultType.normal);
      expect(game().outcomeLabelFor('host'), isNull);
    });

    test('W.O. e desistência dos dois lados', () {
      final wo = game(type: 'walkover', winner: 'opponent');
      expect(wo.outcomeLabelFor('host'), 'Derrota por W.O.');
      expect(wo.outcomeLabelFor('rival'), 'Vitória por W.O.');
      expect(wo.setsLabelFor('host'), 'W.O.');
      final stopped = game(
        type: 'retirement',
        winner: 'team',
        sets: [
          [6, 3],
          [2, 1],
        ],
      );
      expect(stopped.outcomeLabelFor('host'), 'Vitória por desistência');
      expect(stopped.setsLabelFor('rival'), '3-6, 1-2, desistência');
    });
  });

  group('o que vai para o banco', () {
    Map<String, dynamic> map(PeriodScores? s) =>
        periodScoresToMap(s, first: 'home', second: 'away');

    test('vôlei e basquete não mandam as colunas do W.O.', () {
      expect(map((sets: [(25, 20)], tieBreaks: null, outcome: null)), {
        'set_scores': [
          [25, 20],
        ],
        'tie_breaks': null,
      });
      expect(map(null), {
        'set_scores': null,
        'tie_breaks': null,
        'home_score': null,
        'away_score': null,
      });
    });

    test('W.O. vai sem sets e com o vencedor', () {
      expect(
        map((
          sets: [],
          tieBreaks: null,
          outcome: (type: ResultType.walkover, firstWon: false),
        )),
        {
          'set_scores': null,
          'tie_breaks': null,
          'result_type': 'walkover',
          'winner_side': 'away',
        },
      );
    });

    test('placar normal limpa o W.O. de antes', () {
      final row = map((
        sets: [(6, 4), (6, 4)],
        tieBreaks: null,
        outcome: (type: ResultType.normal, firstWon: null),
      ));
      expect(row, containsPair('result_type', 'normal'));
      expect(row, containsPair('winner_side', null));
    });
  });

  test('o que impede salvar uma desistência', () {
    String? problem(List<(int, int)> sets) => tennisRules.games!
        .retirementProblem(sets, format: MatchFormat.superTieBreak);
    expect(problem([]), isNull);
    expect(problem([(6, 3), (2, 1)]), isNull);
    expect(problem([(6, 3)]), isNull);
    expect(problem([(6, 6)]), isNull);
    expect(problem([(6, 4), (4, 6), (11, 12)]), isNull);
    expect(problem([(6, 4), (6, 4)]), contains('terminou jogando'));
    expect(problem([(7, 4)]), startsWith('1º set'));
    expect(problem([(3, 2), (6, 4)]), startsWith('1º set'));
    expect(problem([(6, 4), (6, 4), (1, 0)]), startsWith('Tem set a mais'));
    expect(problem([(6, 4), (4, 6), (13, 10)]), contains('super tie-break'));
  });

  group('tela', () {
    PeriodScores? result;

    Future<void> open(WidgetTester tester, Game g) async {
      result = null;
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
                  requireComplete: true,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> chooseWinner(WidgetTester tester, String name) async {
      await tap(tester, find.byType(DropdownButtonFormField<bool>));
      await tap(tester, find.text(name).last);
    }

    testWidgets('W.O.: sem sets, exige quem venceu', (tester) async {
      await open(tester, game());
      await tap(tester, find.text('W.O.'));
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('6/3 em cada set'), findsOne);
      await tap(tester, find.text('Salvar placar'));
      expect(find.text('Escolha quem venceu.'), findsOne);
      await chooseWinner(tester, 'Rival');
      await tap(tester, find.text('Salvar placar'));
      expect(result?.sets, isEmpty);
      expect(result?.outcome, (type: ResultType.walkover, firstWon: false));
    });

    testWidgets('desistência: aceita o set parado no meio', (tester) async {
      await open(tester, game());
      await tap(tester, find.text('Desistência'));
      await chooseWinner(tester, 'Nós');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '4');
      await tester.enterText(fields.at(1), '2');
      await tap(tester, find.text('Salvar placar'));
      expect(result?.sets, [(4, 2)]);
      expect(result?.outcome, (type: ResultType.retirement, firstWon: true));
    });

    testWidgets('abre com o que estava salvo', (tester) async {
      await open(tester, game(type: 'walkover', winner: 'team'));
      await tap(tester, find.text('Salvar placar'));
      expect(result?.outcome, (type: ResultType.walkover, firstWon: true));
    });

    testWidgets('no vôlei não aparece', (tester) async {
      await open(tester, game(modality: 'volleyball_indoor'));
      expect(find.text('W.O.'), findsNothing);
      expect(find.text('Desistência'), findsNothing);
    });
  });

  group('classificação', () {
    ChampionshipMatch match(
      String home,
      String away,
      int h,
      int a, {
      String stage = 'group',
      String type = 'normal',
      List<List<int>>? sets,
      List<List<int>>? counted,
    }) => ChampionshipMatch.fromMap({
      'id': '$home$away',
      'championship_id': 'c',
      'stage': stage,
      'round': 1,
      'home_id': home,
      'away_id': away,
      'home_score': h,
      'away_score': a,
      'result_type': type,
      'winner_side': type == 'normal'
          ? null
          : h > a
          ? 'home'
          : 'away',
      'set_scores': sets,
      'counted_sets': counted,
    });

    const straight = [
      [6, 0],
      [6, 0],
    ];

    test('na desistência, contam os games completados', () {
      final rows = standings(
        ['a', 'b'],
        [
          match(
            'a',
            'b',
            2,
            0,
            type: 'retirement',
            sets: [
              [6, 3],
              [2, 1],
            ],
            counted: [
              [6, 3],
              [6, 1],
            ],
          ),
        ],
        rules: tennisStandings,
      );
      expect((rows.first.pointsFor, rows.first.pointsAgainst), (12, 4));
      expect(rows.last.eliminated, isFalse);
    });

    List<ChampionshipMatch> walkover(String stage) => [
      // "a" tem duas vitórias e perdeu uma por W.O.
      match('a', 'b', 2, 0, stage: stage, sets: straight),
      match('a', 'c', 2, 0, stage: stage, sets: straight),
      match(
        'd',
        'a',
        2,
        0,
        stage: stage,
        type: 'walkover',
        counted: [
          [6, 3],
          [6, 3],
        ],
      ),
    ];

    test('no grupo, quem perde por W.O. fica por último e não passa', () {
      final rows = standings(
        ['a', 'b', 'c', 'd'],
        walkover('group'),
        rules: tennisStandings,
      );
      expect(rows.first.teamId, 'd');
      expect((rows.last.teamId, rows.last.eliminated), ('a', true));
      expect(bestAtPosition([rows], 3), isEmpty);
    });

    test('nos pontos corridos, o W.O. não elimina', () {
      final rows = standings(
        ['a', 'b', 'c', 'd'],
        walkover('league'),
        rules: tennisStandings,
      );
      expect(rows.first.teamId, 'a');
      expect(rows.any((row) => row.eliminated), isFalse);
    });
  });
}
