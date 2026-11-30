import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/domain/championship_rules.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Etapa 4 da Fase 3: campeonato do basquete.
void main() {
  /// Jogo da liga com os [quarters] (mandante, visitante); o placar é a soma,
  /// como o banco grava.
  ChampionshipMatch match(
    String home,
    String away,
    List<(int, int)> quarters, {
    int round = 1,
  }) {
    final h = quarters.fold(0, (sum, q) => sum + q.$1);
    final a = quarters.fold(0, (sum, q) => sum + q.$2);
    return ChampionshipMatch(
      id: '$home-$away-$round',
      championshipId: 'c',
      stage: MatchStage.league,
      round: round,
      homeId: home,
      awayId: away,
      homeScore: h,
      awayScore: a,
      setScores: quarters,
    );
  }

  test('modelo: sem melhor de, os quartos e as regras do basquete', () {
    final championship = Championship.fromMap({
      'id': 'c',
      'owner_id': 'o',
      'name': 'Copa',
      'modality': 'basketball_court',
      'format': 'league',
      'status': 'draft',
    });
    expect(championship.bestOf, isNull);
    expect(championship.rules, same(basketballRules));
    final m = ChampionshipMatch.fromMap({
      'id': 'm',
      'championship_id': 'c',
      'stage': 'league',
      'round': 1,
      'home_id': 'a',
      'away_id': 'b',
      'home_score': 76,
      'away_score': 72,
      'set_scores': [
        [18, 15],
        [20, 22],
        [17, 19],
        [21, 16],
      ],
    });
    expect(m.setScores, [(18, 15), (20, 22), (17, 19), (21, 16)]);
  });

  test('o resultado do jogo é a soma dos quartos (com a prorrogação)', () {
    expect(
      basketballRules.periodsResult([
        (18, 15),
        (20, 22),
        (17, 19),
        (21, 16),
      ], modality: Modality.basketballCourt),
      (a: 76, b: 72),
    );
    expect(
      basketballRules.periodsResult([
        (20, 20),
        (20, 20),
        (20, 20),
        (20, 20),
        (9, 7),
      ], modality: Modality.basketballCourt),
      (a: 89, b: 87),
    );
    // Empatado ou incompleto: ainda não acabou.
    expect(
      basketballRules.periodsResult([
        (18, 15),
      ], modality: Modality.basketballCourt),
      isNull,
    );
    // No vôlei, sets vencidos (como antes).
    expect(
      volleyballRules.periodsResult(
        [(25, 20), (25, 20), (25, 20)],
        modality: Modality.volleyballIndoor,
        bestOf: 5,
      ),
      (a: 3, b: 0),
    );
    expect(footballRules.periodsResult([(1, 0)], modality: null), isNull);
  });

  test('classificação: 2 por vitória, 1 por derrota, confronto direto', () {
    final table = standings(
      ['a', 'b', 'c'],
      [
        match('a', 'b', [(20, 18), (20, 20), (20, 20), (20, 20)]),
        match('b', 'c', [(30, 10), (30, 10), (30, 10), (30, 10)]),
        match('c', 'a', [(25, 20), (20, 20), (20, 20), (20, 20)]),
      ],
      rules: championshipRulesFor(Modality.basketballCourt),
    );
    // Cada um vence um jogo (3 pontos); entre os três: A -3, B +78, C -75.
    expect(
      [for (final r in table) (r.teamId, r.points)],
      [('b', 3), ('a', 3), ('c', 3)],
    );
  });

  test('textos do campeonato por esporte', () {
    expect(basketballRules.differenceLabel, 'SC');
    expect(volleyballRules.differenceLabel, 'SS');
    expect(footballRules.differenceLabel, 'SG');
    expect(basketballRules.knockoutDescription, contains('prorrogação'));
    expect(footballRules.knockoutDescription, contains('pênaltis'));
    expect(
      volleyballRules.knockoutDescription,
      'Jogos eliminatórios até a final',
    );
    // Sem suspensão por cartão (não há cartão na súmula).
    expect(basketballRules.stat('yellow_cards'), isNull);
  });
}

/// As regras de classificação do esporte da [modality], como a tela usa.
StandingsRules championshipRulesFor(Modality modality) =>
    rulesForModality(modality).standings;
