import '../../athletes/domain/athlete.dart';
import '../../championships/domain/championship.dart';
import '../../games/domain/game.dart';
import '../../games/domain/game_event.dart';
import '../../teams/domain/team.dart';

/// Regras de um esporte: tudo o que muda de um esporte para outro (tempos,
/// titulares, súmula, classificação…) fica aqui, e não espalhado pelas
/// telas: futebol ([footballRules]), vôlei ([volleyballRules]), basquete
/// ([basketballRules]) e tênis ([tennisRules]); ver
/// `docs/multiesporte-fase1.md`.
class SportRules {
  const SportRules({
    required this.sport,
    required this.positions,
    required this.periods,
    required this.periodMinutes,
    required this.fallbackPeriodMinutes,
    required this.starters,
    required this.fallbackStarters,
    required this.hasClock,
    required this.allowsDraw,
    required this.knockoutTiebreak,
    required this.scoreUnit,
    required this.scoringStatKey,
    required this.stats,
    required this.rankings,
    required this.standings,
    required this.eventKinds,
    required this.supportsFieldLineup,
    required this.usesDominantFoot,
    this.knockoutByes = false,
    this.sets,
    this.quarters,
    this.games,
    this.positionsByModality = const {},
  });

  final Sport sport;

  /// Posições oferecidas no cadastro do atleta e nos dados do jogador.
  final List<String> positions;

  /// Como a partida é dividida (tempos, quartos…).
  final PeriodRules periods;

  /// Duração sugerida de cada período, em minutos, por modalidade.
  final Map<Modality, int> periodMinutes;

  /// Duração sugerida quando o jogo não tem modalidade.
  final int fallbackPeriodMinutes;

  /// Quantos titulares começam jogando, por modalidade.
  final Map<Modality, int> starters;

  /// Titulares quando o jogo não tem modalidade.
  final int fallbackStarters;

  /// Se a partida tem relógio (o vôlei, por exemplo, não tem: joga por sets).
  final bool hasClock;

  /// Se o jogo pode terminar empatado (amistoso e pontos corridos).
  final bool allowsDraw;

  /// Como o empate se resolve no mata-mata.
  final KnockoutTiebreak knockoutTiebreak;

  /// Se o mata-mata aceita qualquer número de inscritos, com folgas na primeira
  /// fase (tênis). Nos outros, só 4, 8, 16 ou 32.
  final bool knockoutByes;

  /// Como se chama o ponto do placar ("gol", "ponto"…).
  final ScoreUnit scoreUnit;

  /// A estatística que soma no placar (gols): ordem da súmula e artilheiros
  /// da imagem compartilhada e do banner.
  final String scoringStatKey;

  /// O que cada atleta lança na súmula, na ordem das telas. O craque do jogo
  /// vale para todo esporte e não entra aqui.
  final List<StatDef> stats;

  /// Rankings dos atletas (perfil do time e campeonato).
  final List<RankingDef> rankings;

  /// Pontuação e desempate da classificação.
  final StandingsRules standings;

  /// Lances da súmula ao vivo.
  final List<GameEventKind> eventKinds;

  /// Se tem a escalação desenhada no campo (Premium).
  final bool supportsFieldLineup;

  /// Se o perfil do jogador pede o pé dominante.
  final bool usesDominantFoot;

  /// Placar em sets (vôlei); nulo quando o placar é um número só (futebol).
  final SetRules? sets;

  /// Placar por quarto, somado (basquete); nulo nos outros esportes.
  final QuarterRules? quarters;

  /// Placar em sets contados em games (tênis); nulo nos outros esportes.
  final GameSetRules? games;

  /// Posições de uma modalidade, quando diferem das do esporte (na praia não
  /// há levantador nem líbero).
  final Map<Modality, List<String>> positionsByModality;

  /// Posições oferecidas para um atleta da [modality].
  List<String> positionsFor(Modality? modality) =>
      positionsByModality[modality] ?? positions;

  /// Modalidades do esporte, na ordem do enum.
  List<Modality> get modalities => Modality.of(sport);

  /// Se o placar é lançado por período (sets do vôlei e do tênis, quartos
  /// do basquete), e não gol a gol.
  bool get hasPeriodScores => sets != null || quarters != null || games != null;

  /// Sigla do saldo na classificação: SG (gols), SS (sets) ou SC (cestas).
  String get differenceLabel => switch (sport) {
    Sport.football => 'SG',
    Sport.volleyball => 'SS',
    Sport.basketball => 'SC',
    Sport.tennis => 'SS',
  };

  /// Descrição do mata-mata: como o empate se resolve no esporte.
  String get knockoutDescription => switch (knockoutTiebreak) {
    KnockoutTiebreak.penalties =>
      'Jogos eliminatórios até a final; empate vai para os pênaltis',
    KnockoutTiebreak.overtime =>
      'Jogos eliminatórios até a final; empate vai para a prorrogação',
    KnockoutTiebreak.none => 'Jogos eliminatórios até a final',
  };

  /// Placar final da partida a partir dos [periods] (sets vencidos no vôlei e
  /// no tênis, a soma dos quartos no basquete); nulo se a partida não terminou
  /// ou se o esporte não tem placar por período. [bestOf]: só no vôlei;
  /// [format]: só no tênis.
  ({int a, int b})? periodsResult(
    List<(int, int)> periods, {
    required Modality? modality,
    int? bestOf,
    MatchFormat? format,
  }) {
    if (games case final games?) {
      return games.matchResult(periods, format: format ?? games.defaultFormat);
    }
    if (quarters case final quarters?) {
      return quarters.matchResult(periods, modality: modality);
    }
    if (sets case final sets?) {
      return sets.matchResult(
        periods,
        modality: modality,
        bestOf: bestOf ?? sets.defaultBestOf[modality] ?? 5,
      );
    }
    return null;
  }

  /// Duração sugerida de cada período na [modality].
  int periodMinutesFor(Modality? modality) =>
      periodMinutes[modality] ?? fallbackPeriodMinutes;

  /// Titulares na [modality].
  int startersFor(Modality? modality) => starters[modality] ?? fallbackStarters;

  /// A estatística da súmula com a [key] (nula se o esporte não tem).
  StatDef? stat(String key) {
    for (final stat in stats) {
      if (stat.key == key) return stat;
    }
    return null;
  }
}

/// Divisão da partida.
class PeriodRules {
  const PeriodRules({
    required this.names,
    required this.intervalName,
    required this.hasAddedTime,
  });

  /// Nome de cada período, em ordem ("1º tempo", "2º tempo").
  final List<String> names;

  /// Nome da pausa entre os períodos.
  final String intervalName;

  /// Se o período continua depois do tempo regulamentar (acréscimo).
  final bool hasAddedTime;

  int get count => names.length;
}

/// Desempate do mata-mata.
enum KnockoutTiebreak {
  /// Disputa de pênaltis (placar à parte).
  penalties,

  /// Prorrogação até alguém vencer.
  overtime,

  /// Não há empate (vôlei: sempre há um vencedor de sets).
  none,
}

/// Nome do ponto do placar, no singular e no plural.
class ScoreUnit {
  const ScoreUnit(this.singular, this.plural);

  final String singular;
  final String plural;

  /// "1 gol", "3 gols".
  String count(int value) => '$value ${value == 1 ? singular : plural}';

  /// "Gols", para rótulos.
  String get title =>
      plural.isEmpty ? plural : plural[0].toUpperCase() + plural.substring(1);
}

/// Tipo de estatística da súmula.
enum StatKind {
  /// Contagem (0, 1, 2…), até [StatDef.max] quando tem limite.
  count,

  /// Sim ou não (cartão vermelho).
  flag,
}

/// Destaque da estatística nos quadros de números.
enum StatEmphasis { none, primary, error }

/// Uma estatística da súmula (`game_player_stats`).
class StatDef {
  const StatDef({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.totalsLabel,
    required this.unit,
    this.totalsTooltip,
    this.kind = StatKind.count,
    this.max,
    this.emphasis = StatEmphasis.none,
  });

  /// Nome da coluna no banco (`goals`, `yellow_cards`…).
  final String key;

  /// "Assistências".
  final String label;

  /// "Assist.", no lançamento da súmula.
  final String shortLabel;

  /// Nome nos quadros de totais ("Vermelhos", somando os jogos).
  final String totalsLabel;

  /// Dica do quadro de totais quando o nome é abreviado.
  final String? totalsTooltip;

  /// "1 assistência", "2 assistências" no resumo da súmula; a flag mostra só
  /// o singular ("vermelho").
  final ScoreUnit unit;

  final StatKind kind;

  /// Máximo por jogo (nulo = sem limite; flag é sempre 1).
  final int? max;

  final StatEmphasis emphasis;

  /// Como aparece no resumo da súmula; vazio quando é zero.
  String describe(int value) => switch (kind) {
    _ when value <= 0 => '',
    StatKind.flag => unit.singular,
    StatKind.count => unit.count(value),
  };
}

/// Ranking de atletas por uma estatística ("Artilharia" pelos gols).
class RankingDef {
  const RankingDef({
    required this.title,
    required this.statKey,
    required this.unit,
    this.emptyMessage,
    this.championshipTitle,
  });

  final String title;
  final String statKey;

  /// Depois do número: "5 gols", "3 assist.".
  final String unit;

  /// Mensagem quando ninguém tem a estatística; nula esconde o ranking.
  final String? emptyMessage;

  /// Nome na aba de estatísticas do campeonato, quando é outro ("Garçons"
  /// no time, "Assistências" no campeonato).
  final String? championshipTitle;
}

/// Critério de desempate da classificação, em ordem.
enum StandingsTiebreaker {
  points,
  wins,

  /// Saldo do placar: gols no futebol, sets no vôlei.
  scoreDifference,

  /// Placar marcado: gols no futebol, sets no vôlei.
  scoreFor,

  /// Saldo dentro dos sets: pontos no vôlei, games no tênis.
  pointDifference,

  /// Confronto direto (basquete): só os jogos entre os times empatados até
  /// aqui, pela pontuação, pelo saldo e pelo placar marcado neles.
  headToHead,

  /// Confronto direto só quando os empatados são dois (tênis); com três ou
  /// mais, passa para o próximo critério.
  headToHeadPair,
}

/// Pontuação e desempate da classificação.
class StandingsRules {
  const StandingsRules({
    required this.win,
    required this.draw,
    required this.loss,
    int? closeWin,
    int? closeLoss,
    this.superTieBreakAsGame = false,
    this.walkoverEliminates = false,
    required this.tiebreakers,
  }) : closeWin = closeWin ?? win,
       closeLoss = closeLoss ?? loss;

  final int win;
  final int draw;
  final int loss;

  /// Vitória e derrota apertadas (vôlei: decididas no tie-break, 3x2 ou
  /// 2x1). Sem valor, valem como as outras.
  final int closeWin;
  final int closeLoss;

  /// Tênis: o super tie-break conta como um game no saldo de games (10x8 vira
  /// 1x0).
  final bool superTieBreakAsGame;

  /// Se quem perde por W.O. no grupo está eliminado (tênis, FPT).
  final bool walkoverEliminates;

  /// Quanto o [set] soma no saldo dentro dos sets, de cada lado.
  (int, int) setCount((int, int) set) {
    if (!superTieBreakAsGame || !GameSetRules.isSuperTieBreakScore(set)) {
      return set;
    }
    return set.$1 > set.$2 ? (1, 0) : (0, 1);
  }

  /// Depois deles, vale o nome do time.
  final List<StandingsTiebreaker> tiebreakers;

  /// Pontos de [wins] vitórias (das quais [closeWins] apertadas), [draws]
  /// empates e [losses] derrotas (das quais [closeLosses] apertadas).
  int pointsFor({
    required int wins,
    required int draws,
    required int losses,
    int closeWins = 0,
    int closeLosses = 0,
  }) =>
      (wins - closeWins) * win +
      closeWins * closeWin +
      draws * draw +
      (losses - closeLosses) * loss +
      closeLosses * closeLoss;
}

/// Placar em sets (vôlei): melhor de 3 ou de 5, sets até [pointsPerSet]
/// (pela modalidade) e o último, o tie-break, até [tieBreakPoints], sempre
/// com [minLead] pontos de diferença.
class SetRules {
  const SetRules({
    required this.bestOfOptions,
    required this.defaultBestOf,
    required this.pointsPerSet,
    required this.tieBreakPoints,
    this.minLead = 2,
  });

  /// Melhor de quantos sets dá para escolher (3 ou 5).
  final List<int> bestOfOptions;

  /// Melhor de sugerido por modalidade.
  final Map<Modality, int> defaultBestOf;

  /// Pontos de cada set (menos o tie-break), por modalidade.
  final Map<Modality, int> pointsPerSet;

  final int tieBreakPoints;
  final int minLead;

  /// Sets para vencer a partida: 2 na melhor de 3, 3 na melhor de 5.
  int setsToWin(int bestOf) => bestOf ~/ 2 + 1;

  /// Pontos do set [number] (1, 2…): o último possível é o tie-break.
  int targetFor(Modality? modality, int number, int bestOf) =>
      number == bestOf ? tieBreakPoints : pointsPerSet[modality] ?? 25;

  /// Se o set [a] x [b] terminou valendo: alguém chegou ao [target] com
  /// [minLead] de diferença; passando do [target], só com a diferença
  /// exata (26x24, não 27x24).
  bool isFinishedSet(int a, int b, int target) {
    final high = a > b ? a : b;
    final lead = (a - b).abs();
    if (a < 0 || b < 0 || high < target || lead < minLead) return false;
    return high == target || lead == minLead;
  }

  /// Confere a partida em [sets] (placar de cada set, do time e do
  /// adversário, ou do mandante e do visitante) e devolve os sets vencidos
  /// de cada lado; nulo se não vale (set que não terminou, sets depois de
  /// alguém já ter vencido, ou partida sem vencedor).
  ({int a, int b})? matchResult(
    List<(int, int)> sets, {
    required Modality? modality,
    required int bestOf,
  }) {
    final result = progress(sets, modality: modality, bestOf: bestOf);
    if (result == null) return null;
    final toWin = setsToWin(bestOf);
    return result.a == toWin || result.b == toWin ? result : null;
  }

  /// Como [matchResult], mas aceita a partida em andamento (ninguém venceu
  /// ainda): o placar ao vivo, lançado set a set. Nulo se algum set não
  /// terminou ou se há set depois de alguém já ter vencido.
  ({int a, int b})? progress(
    List<(int, int)> sets, {
    required Modality? modality,
    required int bestOf,
  }) {
    if (!bestOfOptions.contains(bestOf)) return null;
    final toWin = setsToWin(bestOf);
    var (wonA, wonB) = (0, 0);
    for (final (index, (a, b)) in sets.indexed) {
      if (wonA == toWin || wonB == toWin) return null;
      if (!isFinishedSet(a, b, targetFor(modality, index + 1, bestOf))) {
        return null;
      }
      if (a > b) {
        wonA++;
      } else {
        wonB++;
      }
    }
    return (a: wonA, b: wonB);
  }

  /// Se a partida em [result] já tem vencedor.
  bool isOver(({int a, int b}) result, int bestOf) =>
      result.a == setsToWin(bestOf) || result.b == setsToWin(bestOf);

  /// Se o resultado foi apertado (decidido no tie-break: 3x2, 2x1).
  bool isClose(({int a, int b}) result, int bestOf) =>
      (result.a < result.b ? result.a : result.b) == setsToWin(bestOf) - 1;
}

/// Placar por período somado (basquete): [regularPeriods] períodos pela
/// modalidade (4 quartos na quadra, 1 no 3x3) e, empatado no fim, quantas
/// prorrogações forem precisas. O placar do jogo é a soma dos períodos; não
/// há empate.
class QuarterRules {
  const QuarterRules({
    required this.regularPeriods,
    required this.overtimeMinutes,
    this.targetPoints = const {},
  });

  /// Períodos do tempo normal, por modalidade.
  final Map<Modality, int> regularPeriods;

  /// Duração de cada prorrogação.
  final int overtimeMinutes;

  /// Pontos que encerram o jogo antes do tempo (3x3: 21), por modalidade.
  final Map<Modality, int> targetPoints;

  /// Períodos do tempo normal na [modality] (sem modalidade, 4).
  int regularFor(Modality? modality) => regularPeriods[modality] ?? 4;

  /// Nome do período [number] (1, 2…): "1º quarto", "Tempo normal" (um
  /// período só) ou "Prorrogação" ("2ª prorrogação" a partir da segunda).
  String nameFor(Modality? modality, int number) {
    final regular = regularFor(modality);
    if (number <= regular) {
      return regular == 1 ? 'Tempo normal' : '$numberº quarto';
    }
    final overtime = number - regular;
    return overtime == 1 ? 'Prorrogação' : '$overtimeª prorrogação';
  }

  /// Soma dos [periods] lançados até agora (a partida em andamento). Nulo se
  /// algum placar é negativo ou se há prorrogação sem empate no fim do tempo
  /// normal (ou da prorrogação anterior).
  ({int a, int b})? progress(
    List<(int, int)> periods, {
    required Modality? modality,
  }) {
    final regular = regularFor(modality);
    var (sumA, sumB) = (0, 0);
    for (final (index, (a, b)) in periods.indexed) {
      if (a < 0 || b < 0) return null;
      // Prorrogação só depois de um empate.
      if (index >= regular && sumA != sumB) return null;
      sumA += a;
      sumB += b;
    }
    return (a: sumA, b: sumB);
  }

  /// Como [progress], mas só para a partida terminada: o tempo normal
  /// completo e sem empate. Nulo se ainda não acabou.
  ({int a, int b})? matchResult(
    List<(int, int)> periods, {
    required Modality? modality,
  }) {
    final result = progress(periods, modality: modality);
    if (result == null || periods.length < regularFor(modality)) return null;
    return result.a == result.b ? null : result;
  }

  /// Se o tempo normal (ou a prorrogação) acabou empatado e o próximo
  /// período é uma prorrogação.
  bool needsOvertime(List<(int, int)> periods, {required Modality? modality}) {
    final result = progress(periods, modality: modality);
    return result != null &&
        periods.length >= regularFor(modality) &&
        result.a == result.b;
  }
}

/// Formato da partida de tênis (regras da ITF e os alternativos do apêndice
/// VI): quantos sets, até quantos games e se o set decisivo é um super
/// tie-break.
enum MatchFormat {
  superTieBreak(
    'super_tiebreak',
    'Super tie-break',
    'Melhor de 3, com super tie-break até 10 no lugar do 3º set',
    bestOf: 3,
    gamesPerSet: 6,
    decidedBySuperTieBreak: true,
  ),
  fullSets(
    'full_sets',
    '3 sets',
    'Melhor de 3 sets completos, até 6 games',
    bestOf: 3,
    gamesPerSet: 6,
  ),
  shortSets(
    'short_sets',
    'Sets curtos',
    'Melhor de 3 sets até 4 games, com super tie-break no lugar do 3º',
    bestOf: 3,
    gamesPerSet: 4,
    decidedBySuperTieBreak: true,
  ),
  singleSet(
    'single_set',
    'Set único',
    'Um set só, até 6 games',
    bestOf: 1,
    gamesPerSet: 6,
  ),
  bestOfFive(
    'best_of_five',
    '5 sets',
    'Melhor de 5 sets completos, até 6 games',
    bestOf: 5,
    gamesPerSet: 6,
  );

  const MatchFormat(
    this.key,
    this.label,
    this.description, {
    required this.bestOf,
    required this.gamesPerSet,
    this.decidedBySuperTieBreak = false,
  });

  /// Valor no banco.
  final String key;
  final String label;
  final String description;

  final int bestOf;

  /// Games para fechar o set (com 2 de diferença; empatado, tie-break).
  final int gamesPerSet;

  /// Se o set decisivo dá lugar a um super tie-break.
  final bool decidedBySuperTieBreak;

  /// Sets para vencer a partida.
  int get setsToWin => bestOf ~/ 2 + 1;

  /// Se o set [number] (1, 2…) é o super tie-break.
  bool isSuperTieBreak(int number) =>
      decidedBySuperTieBreak && number == bestOf;

  /// Nulo para um formato que esta versão do app não conhece.
  static MatchFormat? tryFromKey(String? key) =>
      values.where((format) => format.key == key).firstOrNull;
}

/// Placar do tênis: sets contados em games, no [MatchFormat] da partida. O
/// placar do jogo é o de sets vencidos; o super tie-break vale um set.
class GameSetRules {
  const GameSetRules({required this.formats, required this.defaultFormat});

  /// Formatos que quem marca o jogo pode escolher, na ordem das telas.
  final List<MatchFormat> formats;
  final MatchFormat defaultFormat;

  /// Pontos do tie-break e do super tie-break, com [minLead] de diferença.
  static const tieBreakPoints = 7;
  static const superTieBreakPoints = 10;
  static const minLead = 2;

  /// "1º set" ou "Super tie-break".
  String nameFor(MatchFormat format, int number) =>
      format.isSuperTieBreak(number) ? 'Super tie-break' : '$numberº set';

  /// Se o placar só pode ser de um super tie-break: um set em games nunca
  /// chega a 10.
  static bool isSuperTieBreakScore((int, int) set) =>
      set.$1 >= superTieBreakPoints || set.$2 >= superTieBreakPoints;

  /// Se o set [a] x [b], até [games], terminou valendo: 6x0 a 6x4, 7x5 ou
  /// 7x6 (no curto, 4x0 a 4x2, 5x3 ou 5x4).
  bool isFinishedSet(int a, int b, int games) {
    final (high, low) = a > b ? (a, b) : (b, a);
    if (low < 0) return false;
    if (high == games) return high - low >= minLead;
    return high == games + 1 && (low == games - 1 || low == games);
  }

  /// Se o set foi decidido no tie-break (7x6; no curto, 5x4).
  bool wentToTieBreak(int a, int b, int games) =>
      (a == games + 1 && b == games) || (b == games + 1 && a == games);

  /// Se o tie-break [a] x [b] até [target] terminou: 2 de diferença e, acima
  /// do [target], só a diferença exata (12x10, não 13x10).
  bool isFinishedTieBreak(int a, int b, int target) {
    final (high, low) = a > b ? (a, b) : (b, a);
    if (low < 0 || high < target || high - low < minLead) return false;
    return high == target || high - low == minLead;
  }

  /// Os tie-breaks para gravar com os [sets]: só ficam os pontos ([typed]) dos
  /// sets decididos no tie-break; nulo se não sobra nenhum.
  List<int?>? tieBreaksFor(
    List<(int, int)> sets,
    List<int?> typed, {
    required MatchFormat format,
  }) {
    final points = [
      for (final (index, (a, b)) in sets.indexed)
        !format.isSuperTieBreak(index + 1) &&
                wentToTieBreak(a, b, format.gamesPerSet)
            ? typed[index]
            : null,
    ];
    return points.any((value) => value != null) ? points : null;
  }

  /// O que impede salvar os [sets], para mostrar a quem lança; nulo se valem.
  /// Com [requireComplete], a partida precisa ter vencedor.
  String? problem(
    List<(int, int)> sets, {
    required MatchFormat format,
    required bool requireComplete,
  }) {
    for (var count = 1; count <= sets.length; count++) {
      if (progress(sets.sublist(0, count), format: format) != null) continue;
      if (count > 1 &&
          isOver(
            progress(sets.sublist(0, count - 1), format: format)!,
            format,
          )) {
        return 'Tem set a mais: a partida já tinha vencedor antes do '
            '${nameFor(format, count).toLowerCase()}.';
      }
      if (format.isSuperTieBreak(count)) {
        return 'O super tie-break vai até $superTieBreakPoints pontos, com '
            '$minLead de diferença.';
      }
      final games = format.gamesPerSet;
      return '${nameFor(format, count)}: vence quem fizer $games games com '
          '$minLead de diferença, ou ${games + 1}x${games - 1}, ou '
          '${games + 1}x$games no tie-break.';
    }
    if (requireComplete && matchResult(sets, format: format) == null) {
      final wins = format.setsToWin;
      return 'A partida ainda não terminou: alguém precisa vencer '
          '$wins ${wins == 1 ? 'set' : 'sets'}.';
    }
    return null;
  }

  /// O que impede salvar os [sets] de quem desistiu; nulo se valem. O último
  /// set pode ter parado no meio, mas a partida não pode ter vencedor.
  String? retirementProblem(
    List<(int, int)> sets, {
    required MatchFormat format,
  }) {
    if (sets.isEmpty) return null;
    if (matchResult(sets, format: format) != null) {
      return 'A partida terminou jogando: escolha "Normal".';
    }
    if (progress(sets, format: format) != null) return null;
    final before = problem(
      sets.sublist(0, sets.length - 1),
      format: format,
      requireComplete: false,
    );
    if (before != null) return before;
    final (a, b) = sets.last;
    final (high, low) = a > b ? (a, b) : (b, a);
    final stopped = format.isSuperTieBreak(sets.length)
        ? high < superTieBreakPoints || high - low < minLead
        : high < format.gamesPerSet ||
              (high == format.gamesPerSet && high - low < minLead);
    final over =
        sets.length > format.bestOf ||
        matchResult(sets.sublist(0, sets.length - 1), format: format) != null;
    return stopped && !over
        ? null
        : problem(sets, format: format, requireComplete: false);
  }

  /// Sets vencidos até agora (a partida em andamento). Nulo se algum set não
  /// terminou ou se há set depois de alguém já ter vencido.
  ({int a, int b})? progress(
    List<(int, int)> sets, {
    required MatchFormat format,
  }) {
    var (wonA, wonB) = (0, 0);
    for (final (index, (a, b)) in sets.indexed) {
      if (isOver((a: wonA, b: wonB), format)) return null;
      final finished = format.isSuperTieBreak(index + 1)
          ? isFinishedTieBreak(a, b, superTieBreakPoints)
          : isFinishedSet(a, b, format.gamesPerSet);
      if (!finished) return null;
      if (a > b) {
        wonA++;
      } else {
        wonB++;
      }
    }
    return (a: wonA, b: wonB);
  }

  /// Como [progress], mas só para a partida terminada.
  ({int a, int b})? matchResult(
    List<(int, int)> sets, {
    required MatchFormat format,
  }) {
    final result = progress(sets, format: format);
    return result != null && isOver(result, format) ? result : null;
  }

  /// Se a partida em [result] já tem vencedor.
  bool isOver(({int a, int b}) result, MatchFormat format) =>
      result.a == format.setsToWin || result.b == format.setsToWin;
}

/// Classificação do futebol: 3 por vitória, 1 por empate; desempate por
/// vitórias, saldo de gols e gols marcados.
const footballStandings = StandingsRules(
  win: 3,
  draw: 1,
  loss: 0,
  tiebreakers: [
    StandingsTiebreaker.points,
    StandingsTiebreaker.wins,
    StandingsTiebreaker.scoreDifference,
    StandingsTiebreaker.scoreFor,
  ],
);

/// Futebol, com as regras de hoje.
const footballRules = SportRules(
  sport: Sport.football,
  positions: footballPositions,
  periods: PeriodRules(
    names: ['1º tempo', '2º tempo'],
    intervalName: 'Intervalo',
    hasAddedTime: true,
  ),
  periodMinutes: {
    Modality.futsal: 20,
    Modality.society: 25,
    Modality.field: 45,
    Modality.beach: 15,
    Modality.challenge: 10,
  },
  fallbackPeriodMinutes: 10,
  starters: {
    Modality.futsal: 5,
    Modality.beach: 5,
    Modality.society: 7,
    Modality.field: 11,
    Modality.challenge: 5,
  },
  fallbackStarters: 5,
  hasClock: true,
  allowsDraw: true,
  knockoutTiebreak: KnockoutTiebreak.penalties,
  scoreUnit: ScoreUnit('gol', 'gols'),
  scoringStatKey: 'goals',
  stats: [
    StatDef(
      key: 'goals',
      label: 'Gols',
      shortLabel: 'Gols',
      totalsLabel: 'Gols',
      unit: ScoreUnit('gol', 'gols'),
      emphasis: StatEmphasis.primary,
    ),
    StatDef(
      key: 'assists',
      label: 'Assistências',
      shortLabel: 'Assist.',
      totalsLabel: 'Assist.',
      totalsTooltip: 'Assistências',
      unit: ScoreUnit('assistência', 'assistências'),
    ),
    StatDef(
      key: 'yellow_cards',
      label: 'Amarelos',
      shortLabel: 'Amarelos',
      totalsLabel: 'Amarelos',
      unit: ScoreUnit('amarelo', 'amarelos'),
      max: 2,
    ),
    StatDef(
      key: 'red_card',
      label: 'Vermelho',
      shortLabel: 'Vermelho',
      totalsLabel: 'Vermelhos',
      unit: ScoreUnit('vermelho', 'vermelhos'),
      kind: StatKind.flag,
      emphasis: StatEmphasis.error,
    ),
  ],
  rankings: [
    RankingDef(
      title: 'Artilharia',
      statKey: 'goals',
      unit: 'gols',
      emptyMessage: 'Nenhum gol lançado nas súmulas ainda.',
    ),
    RankingDef(
      title: 'Garçons',
      statKey: 'assists',
      unit: 'assist.',
      championshipTitle: 'Assistências',
    ),
  ],
  standings: footballStandings,
  eventKinds: GameEventKind.values,
  supportsFieldLineup: true,
  usesDominantFoot: true,
);

/// Classificação do vôlei (padrão CBV/FIVB): vitória por 3x0/3x1 (ou 2x0)
/// vale 3; no tie-break (3x2, 2x1), 2 para quem vence e 1 para quem perde.
/// Desempate por vitórias, saldo de sets e saldo de pontos.
const volleyballStandings = StandingsRules(
  win: 3,
  draw: 0,
  loss: 0,
  closeWin: 2,
  closeLoss: 1,
  tiebreakers: [
    StandingsTiebreaker.points,
    StandingsTiebreaker.wins,
    StandingsTiebreaker.scoreDifference,
    StandingsTiebreaker.pointDifference,
  ],
);

/// Vôlei (Fase 2, docs/multiesporte-fase2-volei.md). Liberado no build
/// 0.1.0+8 (Etapa 7).
const volleyballRules = SportRules(
  sport: Sport.volleyball,
  positions: ['Levantador', 'Oposto', 'Ponteiro', 'Central', 'Líbero'],
  positionsByModality: {
    Modality.volleyballBeach: ['Bloqueador', 'Defensor'],
  },
  periods: PeriodRules(
    names: ['1º set', '2º set', '3º set', '4º set', '5º set'],
    intervalName: 'Intervalo',
    hasAddedTime: false,
  ),
  // Sem relógio: o placar ao vivo é por set.
  periodMinutes: {},
  fallbackPeriodMinutes: 0,
  starters: {Modality.volleyballIndoor: 6, Modality.volleyballBeach: 2},
  fallbackStarters: 6,
  hasClock: false,
  allowsDraw: false,
  knockoutTiebreak: KnockoutTiebreak.none,
  scoreUnit: ScoreUnit('set', 'sets'),
  scoringStatKey: 'points',
  stats: [
    StatDef(
      key: 'points',
      label: 'Pontos',
      shortLabel: 'Pontos',
      totalsLabel: 'Pontos',
      unit: ScoreUnit('ponto', 'pontos'),
      emphasis: StatEmphasis.primary,
    ),
    StatDef(
      key: 'aces',
      label: 'Aces',
      shortLabel: 'Aces',
      totalsLabel: 'Aces',
      unit: ScoreUnit('ace', 'aces'),
    ),
    StatDef(
      key: 'blocks',
      label: 'Bloqueios',
      shortLabel: 'Bloq.',
      totalsLabel: 'Bloq.',
      totalsTooltip: 'Bloqueios',
      unit: ScoreUnit('bloqueio', 'bloqueios'),
    ),
  ],
  rankings: [
    RankingDef(
      title: 'Pontuadores',
      statKey: 'points',
      unit: 'pts',
      emptyMessage: 'Nenhum ponto lançado nas súmulas ainda.',
    ),
    RankingDef(title: 'Aces', statKey: 'aces', unit: 'aces'),
    RankingDef(title: 'Bloqueios', statKey: 'blocks', unit: 'bloq.'),
  ],
  standings: volleyballStandings,
  eventKinds: [],
  supportsFieldLineup: false,
  usesDominantFoot: false,
  sets: SetRules(
    bestOfOptions: [3, 5],
    defaultBestOf: {Modality.volleyballIndoor: 5, Modality.volleyballBeach: 3},
    pointsPerSet: {Modality.volleyballIndoor: 25, Modality.volleyballBeach: 21},
    tieBreakPoints: 15,
  ),
);

/// Classificação do basquete (padrão FIBA): vitória 2, derrota 1, sem
/// empate. Desempate pelo confronto direto, saldo de cestas e cestas pró.
/// (O W.O., que vale 0, ainda não existe no SportLeague.)
const basketballStandings = StandingsRules(
  win: 2,
  draw: 0,
  loss: 1,
  tiebreakers: [
    StandingsTiebreaker.points,
    StandingsTiebreaker.headToHead,
    StandingsTiebreaker.scoreDifference,
    StandingsTiebreaker.scoreFor,
  ],
);

/// Basquete (Fase 3, docs/multiesporte-fase3-basquete.md). Liberado no build
/// 0.1.0+8 (Etapa 6).
const basketballRules = SportRules(
  sport: Sport.basketball,
  positions: ['Armador', 'Ala-armador', 'Ala', 'Ala-pivô', 'Pivô'],
  periods: PeriodRules(
    names: ['1º quarto', '2º quarto', '3º quarto', '4º quarto'],
    intervalName: 'Intervalo',
    hasAddedTime: false,
  ),
  periodMinutes: {Modality.basketballCourt: 10, Modality.basketball3x3: 10},
  fallbackPeriodMinutes: 10,
  starters: {Modality.basketballCourt: 5, Modality.basketball3x3: 3},
  fallbackStarters: 5,
  // Sem relógio ao vivo nesta fase: o placar é lançado por quarto.
  hasClock: false,
  allowsDraw: false,
  knockoutTiebreak: KnockoutTiebreak.overtime,
  scoreUnit: ScoreUnit('ponto', 'pontos'),
  scoringStatKey: 'points',
  stats: [
    StatDef(
      key: 'points',
      label: 'Pontos',
      shortLabel: 'Pontos',
      totalsLabel: 'Pontos',
      unit: ScoreUnit('ponto', 'pontos'),
      // O banco aceita até 199 pontos por jogo no basquete.
      max: 199,
      emphasis: StatEmphasis.primary,
    ),
    StatDef(
      key: 'rebounds',
      label: 'Rebotes',
      shortLabel: 'Reb.',
      totalsLabel: 'Reb.',
      totalsTooltip: 'Rebotes',
      unit: ScoreUnit('rebote', 'rebotes'),
    ),
    StatDef(
      key: 'assists',
      label: 'Assistências',
      shortLabel: 'Assist.',
      totalsLabel: 'Assist.',
      totalsTooltip: 'Assistências',
      unit: ScoreUnit('assistência', 'assistências'),
    ),
  ],
  rankings: [
    RankingDef(
      title: 'Cestinhas',
      statKey: 'points',
      unit: 'pts',
      emptyMessage: 'Nenhum ponto lançado nas súmulas ainda.',
    ),
    RankingDef(title: 'Reboteiros', statKey: 'rebounds', unit: 'reb.'),
    RankingDef(
      title: 'Garçons',
      statKey: 'assists',
      unit: 'assist.',
      championshipTitle: 'Assistências',
    ),
  ],
  standings: basketballStandings,
  eventKinds: [],
  supportsFieldLineup: false,
  usesDominantFoot: false,
  quarters: QuarterRules(
    regularPeriods: {Modality.basketballCourt: 4, Modality.basketball3x3: 1},
    overtimeMinutes: 5,
    targetPoints: {Modality.basketball3x3: 21},
  ),
);

/// Classificação do tênis (Federação Paulista): vitórias, saldo de sets, saldo
/// de games e confronto direto, só com dois empatados. A vitória vale 1 ponto,
/// para os pontos seguirem o número de vitórias.
const tennisStandings = StandingsRules(
  win: 1,
  draw: 0,
  loss: 0,
  superTieBreakAsGame: true,
  walkoverEliminates: true,
  tiebreakers: [
    StandingsTiebreaker.wins,
    StandingsTiebreaker.scoreDifference,
    StandingsTiebreaker.pointDifference,
    StandingsTiebreaker.headToHeadPair,
  ],
);

/// Tênis (Fase 4, docs/multiesporte-fase4-tenis.md). Ainda não liberado.
const tennisRules = SportRules(
  sport: Sport.tennis,
  positions: ['Fundo de quadra', 'Saque e voleio', 'Completo'],
  positionsByModality: {
    Modality.tennisDoubles: ['Lado direito', 'Lado esquerdo'],
  },
  periods: PeriodRules(
    names: ['1º set', '2º set', '3º set', '4º set', '5º set'],
    intervalName: 'Intervalo',
    hasAddedTime: false,
  ),
  // Sem relógio: o placar ao vivo é por set.
  periodMinutes: {},
  fallbackPeriodMinutes: 0,
  starters: {Modality.tennisSingles: 1, Modality.tennisDoubles: 2},
  fallbackStarters: 1,
  hasClock: false,
  allowsDraw: false,
  knockoutTiebreak: KnockoutTiebreak.none,
  knockoutByes: true,
  scoreUnit: ScoreUnit('set', 'sets'),
  // Nenhuma estatística soma no placar do tênis; o ace é o destaque.
  scoringStatKey: 'aces',
  stats: [
    StatDef(
      key: 'aces',
      label: 'Aces',
      shortLabel: 'Aces',
      totalsLabel: 'Aces',
      unit: ScoreUnit('ace', 'aces'),
      max: 99,
      emphasis: StatEmphasis.primary,
    ),
    StatDef(
      key: 'winners',
      label: 'Winners',
      shortLabel: 'Winners',
      totalsLabel: 'Winners',
      totalsTooltip: 'Bolas vencedoras',
      unit: ScoreUnit('winner', 'winners'),
      max: 199,
    ),
    StatDef(
      key: 'double_faults',
      label: 'Duplas faltas',
      shortLabel: 'D. faltas',
      totalsLabel: 'D. faltas',
      totalsTooltip: 'Duplas faltas',
      unit: ScoreUnit('dupla falta', 'duplas faltas'),
      max: 99,
      emphasis: StatEmphasis.error,
    ),
  ],
  rankings: [
    RankingDef(
      title: 'Aces',
      statKey: 'aces',
      unit: 'aces',
      emptyMessage: 'Nenhum ace lançado nas súmulas ainda.',
    ),
    RankingDef(title: 'Winners', statKey: 'winners', unit: 'winners'),
  ],
  standings: tennisStandings,
  eventKinds: [],
  supportsFieldLineup: false,
  usesDominantFoot: false,
  games: GameSetRules(
    formats: MatchFormat.values,
    defaultFormat: MatchFormat.superTieBreak,
  ),
);

/// Esportes liberados nesta versão (os outros ainda não aparecem no app). O
/// vôlei foi liberado na Etapa 7 da Fase 2 e o basquete na Etapa 6 da Fase 3,
/// os dois no build 0.1.0+8.
const supportedSports = [Sport.football, Sport.volleyball, Sport.basketball];

/// Modalidades dos esportes liberados, para as listas de escolha (campeonato,
/// time fictício). Sem os esportes que ainda não aparecem no app.
List<Modality> get availableModalities => [
  for (final sport in supportedSports) ...Modality.of(sport),
];

/// Se a linha do banco (time: coluna `sport`) é de um esporte liberado nesta
/// versão do app. Times de um esporte que o app não conhece, ou que ainda
/// não liberou, ficam de fora das listas (não há regras para mostrá-los).
bool isSupportedSportRow(Map<String, dynamic> row) =>
    supportedSports.contains(Sport.tryFromName(row['sport'] as String?));

/// Se a linha do banco (campeonato, time fictício: coluna `modality`) é de
/// uma modalidade de um esporte liberado nesta versão do app.
bool isSupportedModalityRow(Map<String, dynamic> row) =>
    switch (Modality.tryFromName(row['modality'] as String?)) {
      final modality? => supportedSports.contains(modality.sport),
      null => false,
    };

/// Erro ao abrir algo (um campeonato, por exemplo) de um esporte que esta
/// versão do app ainda não tem.
class UnsupportedSportException implements Exception {
  const UnsupportedSportException();

  @override
  String toString() =>
      'Isto é de um esporte que esta versão do app ainda não tem. '
      'Atualize o app na loja.';
}

/// Regras do [sport] (ter regras não é estar liberado: ver
/// [supportedSports]).
SportRules rulesFor(Sport sport) => switch (sport) {
  Sport.football => footballRules,
  Sport.volleyball => volleyballRules,
  Sport.basketball => basketballRules,
  Sport.tennis => tennisRules,
};

/// Regras do esporte da [modality]; sem modalidade, o futebol.
SportRules rulesForModality(Modality? modality) =>
    rulesFor(modality?.sport ?? Sport.football);

extension TeamSportRules on Team {
  SportRules get rules => rulesFor(sport);
}

extension GameSportRules on Game {
  /// O esporte vem da modalidade (amistosos só entre a mesma modalidade).
  Sport get sport => modality?.sport ?? Sport.football;

  SportRules get rules => rulesFor(sport);
}

extension ChampionshipSportRules on Championship {
  Sport get sport => modality.sport;

  SportRules get rules => rulesFor(sport);
}
