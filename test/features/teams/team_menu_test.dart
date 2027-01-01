import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/core/supabase/supabase_providers.dart';
import 'package:sport_league/features/teams/data/team_rating_repository.dart';
import 'package:sport_league/features/teams/domain/team.dart';
import 'package:sport_league/features/teams/domain/team_rating.dart';
import 'package:sport_league/features/teams/presentation/team_ratings.dart';

const _team = Team(
  id: 't1',
  ownerId: 'owner',
  name: 'Lakers',
  modalities: {Modality.society},
);

class _FakeRatings implements TeamRatingRepository {
  _FakeRatings({this.athlete = true, List<TeamRating>? ratings})
    : ratings = ratings ?? [];

  final bool athlete;
  final List<TeamRating> ratings;
  final saved = <({Map<RatingCriterion, int> scores, String? comment})>[];
  bool left = false;

  @override
  Future<List<TeamRating>> list(String teamId) async => ratings;

  @override
  Future<bool> isActiveAthlete(String teamId, String profileId) async =>
      athlete && !left;

  @override
  Future<void> save({
    required String teamId,
    required String profileId,
    required Map<RatingCriterion, int> scores,
    String? comment,
  }) async => saved.add((scores: scores, comment: comment));

  @override
  Future<void> leave(String teamId) async => left = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TeamRating _rating(String author, int a, int b, int c, {String? comment}) =>
    TeamRating(
      profileId: author,
      author: author,
      scores: {
        RatingCriterion.organization: a,
        RatingCriterion.punctuality: b,
        RatingCriterion.fairPlay: c,
      },
      comment: comment,
      updatedAt: DateTime.now(),
    );

Future<void> _pump(WidgetTester tester, _FakeRatings fake, Widget child) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('u1'),
          teamRatingRepositoryProvider.overrideWithValue(fake),
        ],
        child: MaterialApp(home: child),
      ),
    );

Widget _menuPage() => Scaffold(
  appBar: AppBar(actions: const [TeamMenuButton(team: _team)]),
);

void main() {
  testWidgets('o atleta do time vê avaliar, sair e denunciar', (tester) async {
    await _pump(tester, _FakeRatings(), _menuPage());
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliar time'), findsOneWidget);
    expect(find.text('Sair do time'), findsOneWidget);
    expect(find.text('Denunciar time'), findsOneWidget);
  });

  testWidgets('quem não é do time só denuncia e bloqueia', (tester) async {
    await _pump(tester, _FakeRatings(athlete: false), _menuPage());
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliar time'), findsNothing);
    expect(find.text('Sair do time'), findsNothing);
    expect(find.text('Denunciar time'), findsOneWidget);
    expect(find.text('Bloquear quem administra'), findsOneWidget);
  });

  testWidgets('avalia com as estrelas dos três critérios', (tester) async {
    final fake = _FakeRatings();
    await _pump(tester, fake, _menuPage());
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avaliar time'));
    await tester.pumpAndSettle();

    // Sem as estrelas de todos, não salva.
    final save = find.text('Salvar avaliação');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Dê as estrelas dos três critérios.'), findsOneWidget);
    expect(fake.saved, isEmpty);

    await tester.tap(find.byTooltip('Organização: 5 de 5'));
    await tester.tap(find.byTooltip('Pontualidade: 4 de 5'));
    await tester.tap(find.byTooltip('Fair play: 3 de 5'));
    await tester.enterText(find.byType(TextField), 'Time organizado');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(fake.saved.single.scores, {
      RatingCriterion.organization: 5,
      RatingCriterion.punctuality: 4,
      RatingCriterion.fairPlay: 3,
    });
    expect(fake.saved.single.comment, 'Time organizado');
    expect(find.text('Avaliação salva. Obrigado!'), findsOneWidget);
  });

  testWidgets('sair do time pede confirmação', (tester) async {
    final fake = _FakeRatings();
    await _pump(tester, fake, _menuPage());
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair do time'));
    await tester.pumpAndSettle();

    expect(find.text('Sair do Lakers?'), findsOneWidget);
    await tester.tap(find.text('Ficar'));
    await tester.pumpAndSettle();
    expect(fake.left, isFalse);

    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair do time'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair do time'));
    await tester.pumpAndSettle();
    expect(fake.left, isTrue);
    expect(find.text('Você saiu do Lakers.'), findsOneWidget);
  });

  testWidgets('o perfil mostra a média, os critérios e os comentários', (
    tester,
  ) async {
    final fake = _FakeRatings(
      athlete: false,
      ratings: [
        _rating('Ana', 5, 5, 4, comment: 'Muito pontuais'),
        _rating('Bia', 4, 3, 5),
      ],
    );
    await _pump(
      tester,
      fake,
      const Scaffold(
        body: SingleChildScrollView(child: TeamRatingsSection(team: _team)),
      ),
    );
    await tester.pumpAndSettle();

    // (5+5+4)/3 e (4+3+5)/3: média geral 4,3.
    expect(find.text('4,3'), findsOneWidget);
    expect(find.text('2 avaliações'), findsOneWidget);
    expect(find.text('Muito pontuais'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    // Quem não é do time não avalia.
    expect(find.text('Avaliar'), findsNothing);
  });

  test('a avaliação vem do banco', () {
    final rating = TeamRating.fromMap({
      'profile_id': 'p1',
      'author': 'Ana',
      'avatar_url': null,
      'organization': 5,
      'punctuality': 4,
      'fair_play': 3,
      'comment': '  ',
      'updated_at': '2026-12-01T10:00:00+00:00',
    });
    expect(rating.average, 4);
    expect(rating.comment, isNull);
    expect(rating.scores[RatingCriterion.fairPlay], 3);
  });
}
