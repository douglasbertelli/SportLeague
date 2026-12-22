import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/domain/championship_rules.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Regras do tênis (Etapa 1 da Fase 4), ainda sem liberar.
void main() {
  const rules = tennisRules;
  final games = tennisRules.games!;

  test('tem regras, mas ainda não está liberado', () {
    expect(rulesFor(Sport.tennis), same(tennisRules));
    expect(rulesForModality(Modality.tennisDoubles), same(tennisRules));
    expect(supportedSports, isNot(contains(Sport.tennis)));
    expect(availableModalities, isNot(contains(Modality.tennisSingles)));
    expect(isSupportedSportRow({'sport': 'tennis'}), isFalse);
    expect(isSupportedModalityRow({'modality': 'tennis_singles'}), isFalse);
  });

  test('modalidades, titulares e posições', () {
    expect(rules.modalities, [Modality.tennisSingles, Modality.tennisDoubles]);
    expect(
      [for (final m in rules.modalities) (m.key, m.label)],
      [('tennis_singles', 'Simples'), ('tennis_doubles', 'Duplas')],
    );
    expect(rules.startersFor(Modality.tennisSingles), 1);
    expect(rules.startersFor(Modality.tennisDoubles), 2);
    expect(rules.positionsFor(Modality.tennisSingles), rules.positions);
    expect(rules.positionsFor(Modality.tennisDoubles), [
      'Lado direito',
      'Lado esquerdo',
    ]);
  });

  test('sem relógio, sem empate, placar por set', () {
    expect(rules.hasClock, isFalse);
    expect(rules.allowsDraw, isFalse);
    expect(rules.knockoutTiebreak, KnockoutTiebreak.none);
    expect(rules.hasPeriodScores, isTrue);
    expect(rules.sets, isNull);
    expect(rules.quarters, isNull);
    expect(rules.differenceLabel, 'SS');
  });

  test('súmula e rankings', () {
    expect(
      [for (final s in rules.stats) s.key],
      ['aces', 'winners', 'double_faults'],
    );
    expect(rules.stat('double_faults')!.describe(2), '2 duplas faltas');
    expect([for (final r in rules.rankings) r.title], ['Aces', 'Winners']);
  });

  group('placar', () {
    test('set normal: 6x0 a 6x4, 7x5 e 7x6', () {
      for (final (a, b) in [(6, 0), (6, 4), (7, 5), (7, 6), (4, 6)]) {
        expect(games.isFinishedSet(a, b, 6), isTrue, reason: '$a x $b');
      }
      for (final (a, b) in [(6, 5), (6, 6), (7, 4), (8, 6), (5, 3), (6, -1)]) {
        expect(games.isFinishedSet(a, b, 6), isFalse, reason: '$a x $b');
      }
      expect(games.wentToTieBreak(6, 7, 6), isTrue);
      expect(games.wentToTieBreak(7, 5, 6), isFalse);
    });

    test('set curto: 4x0 a 4x2, 5x3 e 5x4', () {
      for (final (a, b) in [(4, 0), (4, 2), (5, 3), (4, 5)]) {
        expect(games.isFinishedSet(a, b, 4), isTrue, reason: '$a x $b');
      }
      for (final (a, b) in [(4, 3), (5, 2), (6, 4)]) {
        expect(games.isFinishedSet(a, b, 4), isFalse, reason: '$a x $b');
      }
    });

    test('tie-break: 2 de diferença', () {
      expect(games.isFinishedTieBreak(10, 8, 10), isTrue);
      expect(games.isFinishedTieBreak(12, 14, 10), isTrue);
      expect(games.isFinishedTieBreak(10, 9, 10), isFalse);
      expect(games.isFinishedTieBreak(13, 10, 10), isFalse);
      expect(games.isFinishedTieBreak(9, 7, 10), isFalse);
    });

    test('super tie-break no lugar do 3º set', () {
      const format = MatchFormat.superTieBreak;
      expect(games.defaultFormat, format);
      expect(games.nameFor(format, 2), '2º set');
      expect(games.nameFor(format, 3), 'Super tie-break');
      expect(games.matchResult([(6, 4), (3, 6), (10, 8)], format: format), (
        a: 2,
        b: 1,
      ));
      // O 3º set em games não vale neste formato.
      expect(
        games.matchResult([(6, 4), (3, 6), (6, 2)], format: format),
        isNull,
      );
      expect(games.progress([(6, 4), (3, 6)], format: format), (a: 1, b: 1));
      expect(games.matchResult([(6, 4), (3, 6)], format: format), isNull);
      // Set depois de a partida acabar.
      expect(games.progress([(6, 4), (6, 3), (10, 8)], format: format), isNull);
    });

    test('os outros formatos', () {
      expect(
        games.matchResult([
          (6, 4),
          (3, 6),
          (7, 6),
        ], format: MatchFormat.fullSets),
        (a: 2, b: 1),
      );
      expect(
        games.matchResult([
          (6, 4),
          (3, 6),
          (10, 8),
        ], format: MatchFormat.fullSets),
        isNull,
      );
      expect(
        games.matchResult([
          (4, 2),
          (4, 5),
          (7, 10),
        ], format: MatchFormat.shortSets),
        (a: 1, b: 2),
      );
      expect(games.matchResult([(5, 7)], format: MatchFormat.singleSet), (
        a: 0,
        b: 1,
      ));
      expect(
        games.matchResult([(6, 4), (6, 4)], format: MatchFormat.bestOfFive),
        isNull,
      );
      expect(
        games.matchResult([
          (6, 4),
          (6, 4),
          (6, 0),
        ], format: MatchFormat.bestOfFive),
        (a: 3, b: 0),
      );
    });

    test('periodsResult usa o formato; sem ele, o padrão', () {
      expect(
        rules.periodsResult([
          (6, 4),
          (3, 6),
          (10, 8),
        ], modality: Modality.tennisSingles),
        (a: 2, b: 1),
      );
      expect(
        rules.periodsResult(
          [(6, 4)],
          modality: Modality.tennisSingles,
          format: MatchFormat.singleSet,
        ),
        (a: 1, b: 0),
      );
    });

    test('chaves do banco', () {
      for (final format in MatchFormat.values) {
        expect(MatchFormat.tryFromKey(format.key), format);
      }
      expect(MatchFormat.tryFromKey('outro'), isNull);
      expect(MatchFormat.tryFromKey(null), isNull);
    });
  });

  group('classificação (FPT)', () {
    ChampionshipMatch match(String home, String away, List<(int, int)> sets) {
      final result = games.matchResult(
        sets,
        format: MatchFormat.superTieBreak,
      )!;
      return ChampionshipMatch(
        id: '$home-$away',
        championshipId: 'c',
        stage: MatchStage.group,
        round: 1,
        homeId: home,
        awayId: away,
        homeScore: result.a,
        awayScore: result.b,
        setScores: sets,
      );
    }

    List<StandingRow> table(List<String> ids, List<ChampionshipMatch> m) =>
        standings(ids, m, rules: tennisStandings);

    test('o super tie-break vale um set e um game', () {
      final rows = table(
        ['a', 'b'],
        [
          match('a', 'b', [(6, 4), (3, 6), (10, 8)]),
        ],
      );
      final a = rows.first;
      expect(a.teamId, 'a');
      expect(a.points, 1);
      expect(a.goalDifference, 1);
      expect((a.pointsFor, a.pointsAgainst), (10, 10));
    });

    test('três empatados em vitórias: saldo de sets e depois de games', () {
      final rows = table(
        ['a', 'b', 'c'],
        [
          match('a', 'b', [(6, 0), (6, 0)]),
          match('b', 'c', [(6, 4), (6, 4)]),
          match('c', 'a', [(6, 4), (6, 4)]),
        ],
      );
      // Todos com 1 vitória e saldo de sets 0; games: A +8, C 0, B -8.
      expect([for (final r in rows) r.teamId], ['a', 'c', 'b']);
      expect([for (final r in rows) r.pointDifference], [8, 0, -8]);
    });

    test('dois empatados em tudo: confronto direto', () {
      // B venceu A; os dois terminam com 1 vitória e os mesmos saldos.
      final rows = table(
        ['a', 'b', 'c', 'd'],
        [
          match('b', 'a', [(6, 4), (6, 4)]),
          match('a', 'c', [(6, 4), (6, 4)]),
          match('d', 'b', [(6, 4), (6, 4)]),
        ],
      );
      final order = [for (final r in rows) r.teamId];
      final byId = {for (final r in rows) r.teamId: r};
      expect(byId['a']!.pointDifference, byId['b']!.pointDifference);
      expect(order.indexOf('b'), lessThan(order.indexOf('a')));
    });

    test('três empatados em tudo: sem confronto direto, vale o nome', () {
      final rows = table(
        ['c', 'b', 'a'],
        [
          match('a', 'b', [(6, 4), (6, 4)]),
          match('b', 'c', [(6, 4), (6, 4)]),
          match('c', 'a', [(6, 4), (6, 4)]),
        ],
      );
      expect([for (final r in rows) r.teamId], ['a', 'b', 'c']);
    });
  });

  test('o vôlei segue somando todos os pontos dos sets', () {
    expect(volleyballStandings.setCount((25, 20)), (25, 20));
    expect(tennisStandings.setCount((7, 6)), (7, 6));
    expect(tennisStandings.setCount((8, 10)), (0, 1));
  });
}
