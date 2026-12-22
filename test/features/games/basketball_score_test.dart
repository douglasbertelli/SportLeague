import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/games/domain/game.dart';
import 'package:sport_league/features/games/presentation/sets_sheet.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Etapa 3 da Fase 3: placar por quarto do basquete.
void main() {
  Game game({
    Modality modality = Modality.basketballCourt,
    Object? quarters,
    int? mine,
    int? theirs,
  }) => Game.fromMap({
    'id': 'g',
    'team_id': 'host',
    'opponent': 'Rival',
    'opponent_team_id': 'rival',
    'scheduled_at': '2026-11-30T20:00:00Z',
    'modality': modality.key,
    'set_scores': quarters,
    'team_score': mine,
    'opponent_score': theirs,
  });

  test('o basquete lança o placar por período', () {
    expect(basketballRules.hasPeriodScores, isTrue);
    expect(volleyballRules.hasPeriodScores, isTrue);
    expect(footballRules.hasPeriodScores, isFalse);
    expect(game().rules.quarters, isNotNull);
    expect(game().bestOf, isNull);
  });

  group('tela dos quartos', () {
    Future<List<(int, int)>?> open(
      WidgetTester tester,
      Game g, {
      required bool complete,
      required List<(String, String)> typed,
    }) async {
      List<(int, int)>? result;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = (await showSetsSheet(
                  context,
                  game: g,
                  myTeam: 'Nós',
                  opponent: 'Rival',
                  requireComplete: complete,
                ))?.sets,
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Placar por quarto'), findsOne);
      for (final (index, (mine, theirs)) in typed.indexed) {
        if (index > 0) {
          final add = find.textContaining('Adicionar');
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
        }
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(index * 2), mine);
        await tester.enterText(fields.at(index * 2 + 1), theirs);
        await tester.pump();
      }
      final save = find.text('Salvar placar');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('ao vivo salva quarto a quarto', (tester) async {
      final result = await open(
        tester,
        game(),
        complete: false,
        typed: [('18', '15'), ('20', '22')],
      );
      expect(result, [(18, 15), (20, 22)]);
    });

    testWidgets('placar final exige os 4 quartos', (tester) async {
      final result = await open(
        tester,
        game(),
        complete: true,
        typed: [('18', '15')],
      );
      expect(result, isNull);
      expect(find.textContaining('lance os 4 quartos'), findsOne);
    });

    testWidgets('empatado no fim, oferece e aceita a prorrogação', (
      tester,
    ) async {
      final result = await open(
        tester,
        game(),
        complete: true,
        typed: [
          ('20', '20'),
          ('20', '20'),
          ('20', '20'),
          ('20', '20'),
          ('9', '7'),
        ],
      );
      expect(result, [(20, 20), (20, 20), (20, 20), (20, 20), (9, 7)]);
    });

    testWidgets('sem prorrogação, empate no fim não salva como final', (
      tester,
    ) async {
      final result = await open(
        tester,
        game(),
        complete: true,
        typed: [('20', '20'), ('20', '20'), ('20', '20'), ('20', '20')],
      );
      expect(result, isNull);
      expect(find.textContaining('lance a prorrogação'), findsOne);
    });

    testWidgets('3x3: um período só', (tester) async {
      final result = await open(
        tester,
        game(modality: Modality.basketball3x3),
        complete: true,
        typed: [('21', '17')],
      );
      expect(result, [(21, 17)]);
    });
  });

  group('placar ao vivo', () {
    Future<void> show(WidgetTester tester, Game g) => tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveSetsScore(
                team: const Team(id: 'host', ownerId: 'o', name: 'Nós'),
                game: g,
                canEdit: true,
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('mostra a soma em pontos e os quartos', (tester) async {
      await show(
        tester,
        game(
          quarters: [
            [18, 15],
            [20, 22],
          ],
          mine: 38,
          theirs: 37,
        ),
      );
      expect(find.text('38 × 37'), findsOne);
      expect(find.text('pontos'), findsOne);
      expect(find.text('1º quarto: 18 × 15'), findsOne);
      expect(find.text('2º quarto: 20 × 22'), findsOne);
      expect(find.text('Lançar ou corrigir quarto'), findsOne);
    });

    testWidgets('empatado no fim, chama a prorrogação', (tester) async {
      await show(
        tester,
        game(
          quarters: [
            [20, 20],
            [20, 20],
            [20, 20],
            [20, 20],
          ],
          mine: 80,
          theirs: 80,
        ),
      );
      expect(find.text('Empatado: vai para a prorrogação.'), findsOne);
      expect(find.text('Lançar prorrogação'), findsOne);
    });
  });
}
