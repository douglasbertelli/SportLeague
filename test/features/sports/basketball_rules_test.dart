import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/domain/championship_rules.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Regras do basquete (Etapa 1 da Fase 3): existem, mas ainda não estão
/// liberadas.
void main() {
  const rules = basketballRules;
  final quarters = basketballRules.quarters!;

  test('com regras, mas ainda não liberado', () {
    expect(rulesFor(Sport.basketball), same(basketballRules));
    expect(rulesForModality(Modality.basketball3x3), same(basketballRules));
    expect(supportedSports, isNot(contains(Sport.basketball)));
    expect(availableModalities, isNot(contains(Modality.basketballCourt)));
    expect(isSupportedSportRow({'sport': 'basketball'}), isFalse);
    expect(isSupportedModalityRow({'modality': 'basketball_court'}), isFalse);
  });

  test('modalidades: quadra e 3x3, com a chave do banco', () {
    expect(rules.modalities, [
      Modality.basketballCourt,
      Modality.basketball3x3,
    ]);
    expect(Modality.basketballCourt.label, 'Quadra');
    expect(Modality.basketball3x3.label, '3x3');
    expect(Modality.basketballCourt.key, 'basketball_court');
    expect(Modality.basketball3x3.key, 'basketball_3x3');
    expect(Modality.fromName('basketball_3x3'), Modality.basketball3x3);
  });

  test('sem relógio, sem empate, prorrogação e sem escalação no campo', () {
    expect(rules.hasClock, isFalse);
    expect(rules.allowsDraw, isFalse);
    expect(rules.knockoutTiebreak, KnockoutTiebreak.overtime);
    expect(rules.sets, isNull);
    expect(rules.eventKinds, isEmpty);
    expect(rules.supportsFieldLineup, isFalse);
    expect(rules.usesDominantFoot, isFalse);
    expect(rules.scoreUnit.count(1), '1 ponto');
  });

  test('titulares, tempos e posições', () {
    expect(rules.startersFor(Modality.basketballCourt), 5);
    expect(rules.startersFor(Modality.basketball3x3), 3);
    expect(rules.periodMinutesFor(Modality.basketballCourt), 10);
    expect(rules.positions, [
      'Armador',
      'Ala-armador',
      'Ala',
      'Ala-pivô',
      'Pivô',
    ]);
  });

  test('súmula: pontos, rebotes e assistências; rankings', () {
    expect(
      [for (final s in rules.stats) s.key],
      ['points', 'rebounds', 'assists'],
    );
    expect(rules.scoringStatKey, 'points');
    expect(rules.stat('rebounds')!.describe(3), '3 rebotes');
    expect(rules.stat('yellow_cards'), isNull);
    expect(
      [for (final r in rules.rankings) r.title],
      ['Cestinhas', 'Reboteiros', 'Garçons'],
    );
  });

  group('placar por quarto', () {
    const court = Modality.basketballCourt;
    const threes = Modality.basketball3x3;

    test('nomes dos períodos', () {
      expect(quarters.nameFor(court, 1), '1º quarto');
      expect(quarters.nameFor(court, 4), '4º quarto');
      expect(quarters.nameFor(court, 5), 'Prorrogação');
      expect(quarters.nameFor(court, 6), '2ª prorrogação');
      expect(quarters.nameFor(threes, 1), 'Tempo normal');
      expect(quarters.nameFor(threes, 2), 'Prorrogação');
    });

    test('o placar é a soma; em andamento vale', () {
      expect(quarters.progress([(18, 15), (20, 22)], modality: court), (
        a: 38,
        b: 37,
      ));
      expect(
        quarters.matchResult([(18, 15), (20, 22)], modality: court),
        isNull,
      );
      expect(
        quarters.matchResult([
          (18, 15),
          (20, 22),
          (17, 19),
          (21, 16),
        ], modality: court),
        (a: 76, b: 72),
      );
      // Quarto sem cesta também vale.
      expect(quarters.progress([(0, 0)], modality: court), (a: 0, b: 0));
    });

    test('empate no fim pede prorrogação; prorrogação só depois de empate', () {
      final tied = [(20, 20), (20, 20), (20, 20), (20, 20)];
      expect(quarters.matchResult(tied, modality: court), isNull);
      expect(quarters.needsOvertime(tied, modality: court), isTrue);
      expect(quarters.matchResult([...tied, (9, 7)], modality: court), (
        a: 89,
        b: 87,
      ));
      // Prorrogação depois de um vencedor não vale.
      expect(
        quarters.progress([
          (20, 18),
          (20, 20),
          (20, 20),
          (20, 20),
          (5, 3),
        ], modality: court),
        isNull,
      );
      expect(quarters.progress([(-1, 2)], modality: court), isNull);
    });

    test('3x3: um período só', () {
      expect(quarters.matchResult([(21, 17)], modality: threes), (
        a: 21,
        b: 17,
      ));
      expect(quarters.needsOvertime([(15, 15)], modality: threes), isTrue);
      expect(quarters.matchResult([(15, 15), (2, 0)], modality: threes), (
        a: 17,
        b: 15,
      ));
    });
  });

  group('classificação (FIBA)', () {
    ChampionshipMatch match(String home, String away, int h, int a) =>
        ChampionshipMatch(
          id: '$home-$away',
          championshipId: 'c',
          stage: MatchStage.league,
          round: 1,
          homeId: home,
          awayId: away,
          homeScore: h,
          awayScore: a,
        );

    test('vitória 2, derrota 1 (também por 1 ponto)', () {
      final table = standings(
        ['a', 'b'],
        [match('a', 'b', 80, 79)],
        rules: basketballStandings,
      );
      expect(
        [for (final r in table) (r.teamId, r.points)],
        [('a', 2), ('b', 1)],
      );
    });

    test('três empatados: a classificação só dos jogos entre eles', () {
      // Cada um vence um jogo (3 pontos cada); entre os três, o saldo:
      // A +2-20 = -18, B -2+40 = +38, C -40+20 = -20.
      final table = standings(
        ['a', 'b', 'c'],
        [
          match('a', 'b', 70, 68),
          match('b', 'c', 90, 50),
          match('c', 'a', 80, 60),
        ],
        rules: basketballStandings,
      );
      expect(table.map((r) => r.points).toSet(), {3});
      expect([for (final r in table) r.teamId], ['b', 'a', 'c']);
    });

    test('dois empatados: quem venceu o jogo entre eles fica na frente', () {
      // A e B com 3 pontos; B tem saldo bem melhor, mas A venceu B.
      final table = standings(
        ['a', 'b', 'c', 'd'],
        [
          match('a', 'b', 61, 60),
          match('b', 'c', 100, 40),
          match('a', 'd', 50, 70),
        ],
        rules: basketballStandings,
      );
      final byId = {for (final r in table) r.teamId: r};
      expect(byId['a']!.points, 3);
      expect(byId['b']!.points, 3);
      expect(byId['b']!.goalDifference, greaterThan(byId['a']!.goalDifference));
      final order = [for (final r in table) r.teamId];
      expect(order.indexOf('a'), lessThan(order.indexOf('b')));
    });

    test('sem jogo entre os empatados, vale o saldo', () {
      // A e B com 3 pontos, sem jogo entre eles: B tem saldo +10, A 0.
      final table = standings(
        ['a', 'b', 'c', 'd'],
        [
          match('a', 'c', 80, 70),
          match('b', 'c', 90, 70),
          match('d', 'a', 70, 60),
          match('d', 'b', 70, 60),
        ],
        rules: basketballStandings,
      );
      expect(
        [for (final r in table) (r.teamId, r.points)],
        [('d', 4), ('b', 3), ('a', 3), ('c', 2)],
      );
    });
  });

  test('o futebol não muda com o confronto direto', () {
    expect(
      footballStandings.tiebreakers,
      isNot(contains(StandingsTiebreaker.headToHead)),
    );
    expect(
      volleyballStandings.tiebreakers,
      isNot(contains(StandingsTiebreaker.headToHead)),
    );
  });
}
