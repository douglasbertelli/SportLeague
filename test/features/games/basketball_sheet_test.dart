import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship_stats.dart';
import 'package:sport_league/features/games/domain/player_stats.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';

/// Etapa 5 da Fase 3: súmula e rankings do basquete.
void main() {
  // Linha de totais como as funções do banco devolvem para o basquete: as
  // colunas do futebol zeradas e a soma da súmula genérica em `stats`.
  final row = {
    'athlete_id': 'a',
    'name': 'Armador',
    'team_name': 'Time',
    'games': 2,
    'goals': 0,
    'assists': 0,
    'yellow_cards': 0,
    'red_cards': 0,
    'best_player': 1,
    'stats': {'points': 219, 'rebounds': 12, 'assists': 7},
  };

  test('totais do atleta: pontos, rebotes e assistências da súmula', () {
    final totals = AthleteTotals.fromMap(row);
    expect([
      for (final stat in basketballRules.stats) totals.value(stat.key),
    ], [219, 12, 7]);
  });

  test('rankings do campeonato: as assistências vêm da súmula', () {
    final player = StatsPlayer.fromMap(row);
    expect(player.value('assists'), 7);
    expect(player.value('rebounds'), 12);
  });

  test('no futebol, a súmula e a coluna dão o mesmo número', () {
    final football = {
      ...row,
      'goals': 3,
      'assists': 2,
      'stats': {'goals': 3, 'assists': 2, 'yellow_cards': 0, 'red_card': 0},
    };
    expect(AthleteTotals.fromMap(football).assists, 2);
    // Banco antes da súmula genérica: a coluna.
    expect(statsTotal({'assists': 4}, 'assists'), 4);
    expect(statsTotal({}, 'assists'), 0);
  });

  test('súmula do jogo: lê e grava as chaves do basquete', () {
    final stats = PlayerGameStats.fromMap({
      'game_id': 'g',
      'team_id': 't',
      'athlete_id': 'a',
      'goals': 0,
      'assists': 0,
      'yellow_cards': 0,
      'red_card': false,
      'best_player': false,
      'stats': {'points': 20, 'rebounds': 5, 'assists': 3},
    });
    expect(stats.value('points'), 20);
    expect(stats.value('assists'), 3);
    final keys = [for (final stat in basketballRules.stats) stat.key];
    expect(stats.toMap(statKeys: keys)['stats'], {
      'points': 20,
      'rebounds': 5,
      'assists': 3,
    });
    expect(basketballRules.stat('points')!.max, 199);
  });
}
