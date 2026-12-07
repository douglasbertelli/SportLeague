import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/teams/data/opponent_rating_repository.dart';
import 'package:sport_league/features/teams/domain/opponent_rating.dart';
import 'package:sport_league/features/teams/domain/team.dart';
import 'package:sport_league/features/teams/domain/team_rating.dart';
import 'package:sport_league/features/teams/presentation/team_reputation.dart';

import 'fakes.dart';

const _team = Team(
  id: 't1',
  ownerId: 'owner',
  name: 'Lakers',
  modalities: {Modality.society},
);

OpponentRating _rating(String team, int a, int b, int c, {String? comment}) =>
    OpponentRating(
      gameId: 'g-$team',
      raterTeamId: 'id-$team',
      raterName: team,
      playedAt: DateTime(2026, 11, 28),
      scores: {
        RatingCriterion.organization: a,
        RatingCriterion.punctuality: b,
        RatingCriterion.fairPlay: c,
      },
      comment: comment,
      updatedAt: DateTime.now(),
    );

Future<void> _pump(WidgetTester tester, List<OpponentRating> ratings) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [
          opponentRatingRepositoryProvider.overrideWithValue(
            FakeOpponentRatingRepository(byTeam: {'t1': ratings}),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeamReputationSection(team: _team),
            ),
          ),
        ),
      ),
    );

void main() {
  test('a nota de 0 a 10 é a média das estrelas × 2', () {
    final reputation = TeamReputation([
      _rating('A', 5, 5, 5),
      _rating('B', 3, 4, 2),
    ]);
    // Médias 5 e 3 → 4 estrelas → 8 de 10.
    expect(reputation.score, 8);
    expect(reputation.averageOf(RatingCriterion.punctuality), 4.5);
    expect(TeamReputation(const []).score, isNull);
  });

  testWidgets('o perfil mostra o círculo, os critérios e as avaliações', (
    tester,
  ) async {
    await _pump(tester, [
      _rating('Real Bairro', 5, 5, 5, comment: 'Time organizado'),
      _rating('Unidos FC', 3, 4, 2),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Reputação'), findsOneWidget);
    expect(find.text('8,0'), findsOneWidget);
    expect(tester.widget<ReputationRing>(find.byType(ReputationRing)).score, 8);
    expect(find.text('2 avaliações'), findsOneWidget);
    expect(find.text('Real Bairro'), findsOneWidget);
    expect(find.text('Time organizado'), findsOneWidget);
    expect(find.textContaining('Jogo de 28/11/2026'), findsNWidgets(2));
  });

  testWidgets('sem avaliações, o círculo fica vazio e explica', (tester) async {
    await _pump(tester, const []);
    await tester.pumpAndSettle();

    expect(
      tester.widget<ReputationRing>(find.byType(ReputationRing)).score,
      isNull,
    );
    expect(find.text('–'), findsOneWidget);
    expect(find.text('Sem avaliações'), findsOneWidget);
  });
}
