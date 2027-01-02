import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/core/theme/app_theme.dart';
import 'package:sport_league/features/athletes/domain/athlete.dart';
import 'package:sport_league/features/athletes/presentation/athlete_profile_widgets.dart';
import 'package:sport_league/features/games/domain/player_stats.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  ThemeData? theme,
}) async {
  // O celular mais estreito em uso.
  tester.view.physicalSize = const Size(320, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: Scaffold(
        body: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: ListView(padding: const EdgeInsets.all(16), children: [child]),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('cartão do atleta mostra nome, posição e número', (tester) async {
    const athlete = Athlete(
      id: 'a1',
      teamId: 't1',
      name: 'Robben',
      position: 'Atacante',
      jerseyNumber: 11,
    );
    await _pump(tester, const AthleteHeroCard(athlete: athlete));
    expect(find.text('Robben'), findsOneWidget);
    expect(find.text('Atacante · Nº 11'), findsOneWidget);
  });

  testWidgets('cartão aguenta nome comprido e letra grande', (tester) async {
    const athlete = Athlete(
      id: 'a1',
      teamId: 't1',
      name: 'Maximiliano Albuquerque Cavalcanti de Vasconcelos',
      position: 'Centroavante',
      jerseyNumber: 99,
    );
    await _pump(
      tester,
      const AthleteHeroCard(athlete: athlete),
      textScale: 2,
      theme: AppTheme.light(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('média de gols por jogo', (tester) async {
    await _pump(
      tester,
      const AthleteNumbers(
        totals: AthleteTotals(athleteId: 'a1', name: 'Zé', games: 4, goals: 6),
        rules: footballRules,
      ),
    );
    expect(find.text('1,5 por jogo'), findsOneWidget);
    expect(find.text('Assistências'), findsOneWidget);
    expect(find.text('Vermelhos'), findsOneWidget);
    expect(find.textContaining('Nenhum jogo'), findsNothing);
  });

  for (final rules in [footballRules, volleyballRules, basketballRules]) {
    testWidgets('sem jogos, com letra grande: ${rules.sport.label}', (
      tester,
    ) async {
      await _pump(
        tester,
        AthleteNumbers(
          totals: const AthleteTotals(athleteId: 'a1', name: 'Zé'),
          rules: rules,
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('por jogo'), findsNothing);
      await tester.scrollUntilVisible(find.textContaining('Nenhum jogo'), 200);
    });
  }
}
