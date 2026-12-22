import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/domain/championship_rules.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

/// Etapa 5 da Fase 4: campeonato do tênis.
void main() {
  Championship championship(
    ChampionshipFormat format, {
    Modality modality = Modality.tennisSingles,
    MatchFormat? matchFormat,
    bool noAd = false,
  }) => Championship(
    id: 'c',
    ownerId: 'o',
    name: 'Aberto',
    modality: modality,
    format: format,
    matchFormat: matchFormat,
    noAd: noAd,
  );

  test('grava o formato da partida só no tênis', () {
    final map = championship(
      ChampionshipFormat.league,
      matchFormat: MatchFormat.superTieBreak,
      noAd: true,
    ).toMap();
    expect(map['match_format'], 'super_tiebreak');
    expect(map['no_ad'], isTrue);
    for (final modality in [Modality.society, Modality.volleyballIndoor]) {
      final other = championship(
        ChampionshipFormat.league,
        modality: modality,
      ).toMap();
      expect(other.containsKey('match_format'), isFalse);
      expect(other.containsKey('no_ad'), isFalse);
    }
  });

  test('texto do formato da partida', () {
    expect(championship(ChampionshipFormat.league).matchFormatLabel, isNull);
    expect(
      championship(
        ChampionshipFormat.league,
        matchFormat: MatchFormat.superTieBreak,
        noAd: true,
      ).matchFormatLabel,
      '${MatchFormat.superTieBreak.label} · sem vantagem',
    );
  });

  test(
    'mata-mata: qualquer número a partir de 3; nos outros esportes, não',
    () {
      final tennis = championship(ChampionshipFormat.knockout);
      expect(cannotGenerate(tennis, 2), contains('pelo menos 3'));
      for (final n in [3, 4, 5, 6, 7, 8, 13, 33]) {
        expect(cannotGenerate(tennis, n), isNull, reason: '$n');
      }
      final football = championship(
        ChampionshipFormat.knockout,
        modality: Modality.society,
      );
      expect(cannotGenerate(football, 5), contains('4, 8, 16 ou 32'));
      expect(cannotGenerate(football, 8), isNull);
      expect(knockoutByes(football, 5), 0);
    },
  );

  test('sorteio com folgas: todos entram uma vez e sai um campeão', () {
    final tennis = championship(ChampionshipFormat.knockout);
    for (var n = 3; n <= 33; n++) {
      final ids = [for (var i = 0; i < n; i++) 't$i'];
      final plan = planChampionship(tennis, ids, random: Random(n));
      // Um jogo elimina um: n - 1 jogos.
      expect(plan, hasLength(n - 1), reason: '$n');
      final placed = [
        for (final m in plan) ...[?m.homeId, ?m.awayId],
      ];
      expect(placed.toSet(), ids.toSet(), reason: '$n');
      expect(placed, hasLength(n), reason: '$n');
      // Quem folga já entra na segunda fase.
      final second = [
        for (final m in plan)
          if (m.round == 2) ...[?m.homeId, ?m.awayId],
      ];
      expect(second, hasLength(knockoutByes(tennis, n)), reason: '$n');
      // Todo jogo depois da primeira fase recebe os dois lados.
      final fed = {
        for (final m in plan) (m.round + 1, m.slot ~/ 2, m.slot.isEven),
      };
      for (final m in plan.where((m) => m.round > 1)) {
        expect(m.homeId != null, !fed.contains((m.round, m.slot, true)));
        expect(m.awayId != null, !fed.contains((m.round, m.slot, false)));
      }
    }
  });

  test('o sorteio muda quem folga', () {
    final tennis = championship(ChampionshipFormat.knockout);
    final ids = ['a', 'b', 'c', 'd', 'e'];
    final resting = {
      for (var seed = 0; seed < 40; seed++)
        for (final m in planChampionship(tennis, ids, random: Random(seed)))
          if (m.round == 2) ...[?m.homeId, ?m.awayId],
    };
    expect(resting, ids.toSet());
  });

  test('formato recomendado pelo número de confirmados', () {
    final knockout = championship(ChampionshipFormat.knockout);
    final league = championship(ChampionshipFormat.league);
    expect(formatHint(knockout, 2), isNull);
    expect(formatHint(knockout, 3), contains('pontos corridos'));
    expect(formatHint(knockout, 4), contains('pontos corridos'));
    expect(formatHint(knockout, 5), isNull);
    expect(formatHint(league, 4), isNull);
    expect(formatHint(league, 5), contains('mata-mata'));
    expect(formatHint(championship(ChampionshipFormat.groups), 8), isNull);
    expect(
      formatHint(
        championship(ChampionshipFormat.league, modality: Modality.society),
        10,
      ),
      isNull,
    );
  });
}
