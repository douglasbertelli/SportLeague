import '../../sports/domain/sport_rules.dart' show MatchFormat;
import '../../teams/domain/team.dart';
import '../../venues/domain/venue.dart';
import 'match_clock.dart';

/// Situação guardada no banco. "Realizado" é derivado: marcado com a data já
/// passada (ver [Game.stageAt]).
enum GameStatus {
  /// Contra time da plataforma, aguardando o adversário aceitar.
  pending,
  scheduled,
  canceled;

  static GameStatus fromName(String value) =>
      GameStatus.values.firstWhere((status) => status.name == value);
}

/// Abas da lista de jogos, na ordem em que aparecem.
enum GameStage {
  scheduled('Marcados'),
  pending('Pendentes'),
  played('Realizados'),
  canceled('Cancelados');

  const GameStage(this.label);

  final String label;
}

/// De qual campeonato e fase é um jogo de campeonato.
class GameChampionship {
  const GameChampionship({
    required this.championshipId,
    required this.name,
    required this.stageLabel,
    this.guestLogoUrl,
  });

  /// Nulo para amistoso (sem `championship_match` no select).
  static GameChampionship? fromMap(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final championship = value['championship'] as Map<String, dynamic>?;
    if (championship == null) return null;
    final round = value['round'] as int;
    // O lado fictício (se houver): o símbolo vem da inscrição, que os dois
    // times veem (o fictício em si só o dono vê).
    final guest = [value['home'], value['away']]
        .whereType<Map<String, dynamic>>()
        .where((side) => side['guest_team_id'] != null)
        .firstOrNull;
    return GameChampionship(
      championshipId: championship['id'] as String,
      name: championship['name'] as String,
      stageLabel: switch (value['stage']) {
        'group' => 'Grupo ${value['group_label']} · Rodada $round',
        'knockout' => 'Mata-mata',
        _ => 'Rodada $round',
      },
      guestLogoUrl: guest?['logo_url'] as String?,
    );
  }

  final String championshipId;
  final String name;

  /// "Rodada 3", "Grupo A · Rodada 1" ou "Mata-mata".
  final String stageLabel;

  /// Símbolo do time fictício do jogo (o adversário de quem joga em casa).
  final String? guestLogoUrl;
}

/// Amistoso marcado pelo time [teamId]. O adversário é um time da plataforma
/// ([opponentTeamId]) ou um time fictício do administrador
/// ([opponentGuestId]); [opponent] guarda o nome para exibir mesmo se o time
/// for excluído. Contra um time da plataforma, o jogo aparece para os dois
/// times; os campos ficam do ponto de vista de quem marcou. O placar é lançado
/// em outra tela.
class Game {
  const Game({
    this.id,
    required this.teamId,
    required this.opponent,
    required this.scheduledAt,
    this.hostTeamName,
    this.hostLogoUrl,
    this.hostCity,
    this.opponentLogoUrl,
    this.opponentCity,
    this.status = GameStatus.scheduled,
    this.canceledByTeamId,
    this.cancelReason,
    this.hostIsHome = true,
    this.modality,
    this.opponentTeamId,
    this.opponentGuestId,
    this.venueId,
    this.venue,
    this.location,
    this.teamScore,
    this.opponentScore,
    this.bestOf,
    this.setScores,
    this.matchFormat,
    this.noAd = false,
    this.tieBreaks,
    this.resultType = ResultType.normal,
    this.hostWon,
    this.clock,
    this.championship,
  });

  factory Game.fromMap(Map<String, dynamic> map) {
    // Times carregados junto (select com host e opponent_team).
    final host = map['host'] as Map<String, dynamic>?;
    final opponentTeam = map['opponent_team'] as Map<String, dynamic>?;
    return Game(
      id: map['id'] as String,
      teamId: map['team_id'] as String,
      hostTeamName: host?['name'] as String?,
      hostLogoUrl: host?['logo_url'] as String?,
      hostCity: host?['city'] as String?,
      // Time da plataforma; senão o fictício (o dono vê o dele) ou, em jogo
      // de campeonato, o símbolo guardado na inscrição.
      opponentLogoUrl:
          opponentTeam?['logo_url'] as String? ??
          (map['opponent_guest'] as Map<String, dynamic>?)?['logo_url']
              as String? ??
          GameChampionship.fromMap(map['championship_match'])?.guestLogoUrl,
      opponentCity: opponentTeam?['city'] as String?,
      status: GameStatus.fromName(map['status'] as String? ?? 'scheduled'),
      canceledByTeamId: map['canceled_by_team_id'] as String?,
      cancelReason: map['cancel_reason'] as String?,
      hostIsHome: map['host_is_home'] as bool? ?? true,
      opponent: map['opponent'] as String,
      scheduledAt: DateTime.parse(map['scheduled_at'] as String).toLocal(),
      modality: switch (map['modality']) {
        final String name => Modality.tryFromName(name),
        _ => null,
      },
      opponentTeamId: map['opponent_team_id'] as String?,
      opponentGuestId: map['opponent_guest_id'] as String?,
      venueId: map['venue_id'] as String?,
      venue: switch (map['venue']) {
        final Map<String, dynamic> venue => Venue.fromMap(venue),
        _ => null,
      },
      location: map['location'] as String?,
      teamScore: map['team_score'] as int?,
      opponentScore: map['opponent_score'] as int?,
      bestOf: map['best_of'] as int?,
      setScores: parseSetScores(map['set_scores']),
      matchFormat: MatchFormat.tryFromKey(map['match_format'] as String?),
      noAd: map['no_ad'] as bool? ?? false,
      tieBreaks: parseTieBreaks(map['tie_breaks']),
      resultType: ResultType.fromKey(map['result_type'] as String?),
      hostWon: switch (map['winner_side']) {
        final String side => side == 'team',
        _ => null,
      },
      clock: MatchClock.fromMap(map),
      championship: GameChampionship.fromMap(map['championship_match']),
    );
  }

  /// Jogo de campeonato (o organizador marca; o mandante lança o placar).
  final GameChampionship? championship;

  bool get isChampionship => championship != null;

  /// Nulo antes de o jogo ser salvo.
  final String? id;

  /// Time que marcou o jogo (o único que pode editá-lo).
  final String teamId;

  /// Nome, logo e cidade do time que marcou e do time adversário da
  /// plataforma, carregados junto com o jogo para o card; não são salvos.
  final String? hostTeamName;
  final String? hostLogoUrl;
  final String? hostCity;
  final String? opponentLogoUrl;
  final String? opponentCity;

  /// Definida pelo banco ao marcar e nas respostas (aceitar, cancelar); não é
  /// enviada pelo formulário.
  final GameStatus status;

  /// Time que cancelou ou recusou; nulo se o adversário foi excluído.
  final String? canceledByTeamId;

  /// Motivo que quem cancelou escreveu; os dois times veem.
  final String? cancelReason;

  /// Se o time que marcou joga como mandante; o adversário fica com o lado
  /// oposto.
  final bool hostIsHome;

  /// Nome do adversário.
  final String opponent;

  /// Data e hora no fuso do aparelho.
  final DateTime scheduledAt;

  /// Nulo em jogos marcados antes deste campo; o formulário exige ao salvar.
  final Modality? modality;
  final String? opponentTeamId;
  final String? opponentGuestId;

  /// Local da partida. Jogos antigos têm só o texto em [location].
  final String? venueId;

  /// Local carregado junto com o jogo (select com venue); não é salvo.
  final Venue? venue;
  final String? location;
  final int? teamScore;
  final int? opponentScore;

  /// Vôlei: melhor de 3 ou de 5 (o banco põe o padrão da modalidade).
  final int? bestOf;

  /// Vôlei: o placar de cada set lançado, na visão de quem marcou o jogo
  /// (time, adversário); [teamScore] e [opponentScore] são os sets vencidos.
  final List<(int, int)>? setScores;

  /// Tênis: o formato da partida (o banco põe o super tie-break se não vier).
  final MatchFormat? matchFormat;

  /// Tênis: sem vantagem; no 40 iguais, o próximo ponto decide o game.
  final bool noAd;

  /// Tênis: um item por set, com os pontos de quem perdeu o tie-break; nulo
  /// no set sem tie-break ou sem os pontos lançados.
  final List<int?>? tieBreaks;

  /// Tênis: se terminou jogando, por W.O. ou por desistência.
  final ResultType resultType;

  /// No W.O. e na desistência, se quem marcou o jogo venceu.
  final bool? hostWon;

  /// Relógio da partida; nulo enquanto não foi iniciado. Controlado só pelas
  /// ações do relógio (não é enviado pelo formulário).
  final MatchClock? clock;

  bool get hasScore => teamScore != null && opponentScore != null;

  /// Quanto tempo depois do início o jogo conta como em andamento.
  static const liveWindow = Duration(hours: 2);

  /// Marcado e já começou há menos de [liveWindow] (o placar vai sendo
  /// atualizado durante o jogo), ou com o relógio rodando (começou antes ou
  /// passou do tempo).
  bool isLiveAt(DateTime now) =>
      status == GameStatus.scheduled &&
      ((clock?.inPlay ?? false) ||
          (!scheduledAt.isAfter(now) &&
              now.isBefore(scheduledAt.add(liveWindow))));

  /// Terminou: o relógio foi encerrado ou, sem relógio rodando, já passou o
  /// tempo de jogo ([liveWindow]).
  bool isFinishedAt(DateTime now) =>
      status == GameStatus.scheduled &&
      !scheduledAt.isAfter(now) &&
      (clock?.phase == MatchPhase.finished || !isLiveAt(now));

  /// Aba em que o jogo aparece no momento [now]. O jogo em andamento continua
  /// em Marcados; só vai para Realizados depois de terminar.
  GameStage stageAt(DateTime now) => switch (status) {
    GameStatus.pending => GameStage.pending,
    GameStatus.canceled => GameStage.canceled,
    GameStatus.scheduled when isFinishedAt(now) => GameStage.played,
    GameStatus.scheduled => GameStage.scheduled,
  };

  /// Se o time [viewerTeamId] marcou o jogo (senão, é o adversário).
  bool isHostedBy(String viewerTeamId) => teamId == viewerTeamId;

  /// Se o time [viewerTeamId] joga como mandante.
  bool isHomeFor(String viewerTeamId) =>
      isHostedBy(viewerTeamId) ? hostIsHome : !hostIsHome;

  /// Se o time [viewerTeamId] cancelou ou recusou o jogo.
  bool wasCanceledBy(String viewerTeamId) => canceledByTeamId == viewerTeamId;

  /// Nome do outro time, do ponto de vista de [viewerTeamId].
  String opponentNameFor(String viewerTeamId) =>
      isHostedBy(viewerTeamId) ? opponent : hostTeamName ?? 'Time adversário';

  /// Logo do outro time, do ponto de vista de [viewerTeamId] (nulo para time
  /// fictício ou sem logo).
  String? opponentLogoFor(String viewerTeamId) =>
      isHostedBy(viewerTeamId) ? opponentLogoUrl : hostLogoUrl;

  /// Id do outro time, do ponto de vista de [viewerTeamId] (nulo para time
  /// fictício ou excluído).
  String? opponentTeamIdFor(String viewerTeamId) =>
      isHostedBy(viewerTeamId) ? opponentTeamId : teamId;

  /// Cidade do outro time, do ponto de vista de [viewerTeamId].
  String? opponentCityFor(String viewerTeamId) =>
      isHostedBy(viewerTeamId) ? opponentCity : hostCity;

  /// Placar "mine × theirs" do ponto de vista de [viewerTeamId]; nulo sem
  /// placar.
  (int, int)? scoreFor(String viewerTeamId) {
    if (!hasScore) return null;
    return isHostedBy(viewerTeamId)
        ? (teamScore!, opponentScore!)
        : (opponentScore!, teamScore!);
  }

  /// Sets lançados do ponto de vista de [viewerTeamId] (mine, theirs); nulo
  /// sem sets (futebol, ou vôlei ainda sem placar).
  List<(int, int)>? setScoresFor(String viewerTeamId) {
    final sets = setScores;
    if (sets == null) return null;
    return isHostedBy(viewerTeamId)
        ? sets
        : [for (final (a, b) in sets) (b, a)];
  }

  /// "Vitória por W.O." ou "Derrota por desistência" do ponto de vista de
  /// [viewerTeamId]; nulo na partida que terminou jogando.
  String? outcomeLabelFor(String viewerTeamId) {
    if (resultType == ResultType.normal || hostWon == null) return null;
    final won = hostWon == isHostedBy(viewerTeamId);
    return '${won ? 'Vitória' : 'Derrota'} por ${resultType.label}';
  }

  /// "25-20, 23-25, 25-18" (no tênis, "7-6(5), 6-3", "W.O." ou
  /// "6-3, 2-1, desistência") do ponto de vista de [viewerTeamId]; nulo sem
  /// sets.
  String? setsLabelFor(String viewerTeamId) =>
      setsText(setScoresFor(viewerTeamId), tieBreaks, resultType);

  /// "Vitória 3 x 1", "Empate 2 x 2" ou "Derrota 0 x 1" do ponto de vista de
  /// [viewerTeamId]; nulo sem placar.
  String? resultLabelFor(String viewerTeamId) {
    if (!hasScore) return null;
    final (mine, theirs) = isHostedBy(viewerTeamId)
        ? (teamScore!, opponentScore!)
        : (opponentScore!, teamScore!);
    final result = switch (mine.compareTo(theirs)) {
      > 0 => 'Vitória',
      0 => 'Empate',
      _ => 'Derrota',
    };
    return '$result $mine x $theirs';
  }

  /// Campos editados no formulário (o placar fica de fora).
  Map<String, dynamic> toMap() {
    final location = this.location?.trim();
    return {
      'team_id': teamId,
      'opponent': opponent.trim(),
      'opponent_team_id': opponentTeamId,
      'opponent_guest_id': opponentGuestId,
      'modality': modality?.key,
      'host_is_home': hostIsHome,
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'venue_id': venueId,
      // Só o vôlei tem melhor de; no futebol fica nulo.
      'best_of': bestOf,
      // Formato e no-ad são só do tênis.
      'match_format': matchFormat?.key,
      'no_ad': noAd,
      'location': location == null || location.isEmpty ? null : location,
    };
  }
}

/// Sigla de 3 letras do time para o placar ("Unidos FC" → "UNI",
/// "Juventude Oeste" → "JUV"): a primeira palavra com 3 letras ou mais, sem
/// acento e em maiúsculas. Sem palavra assim, as iniciais.
String teamAbbreviation(String name) {
  const accents = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'ê': 'e',
    'è': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ò': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  final words = name
      .toLowerCase()
      .split('')
      .map((char) => accents[char] ?? char)
      .join()
      .split(RegExp('[^a-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  final long = words.where((word) => word.length >= 3).firstOrNull;
  final abbreviation = long != null
      ? long.substring(0, 3)
      : words.map((word) => word[0]).take(3).join();
  return abbreviation.toUpperCase();
}

/// Sets do banco (`[[25, 20], [23, 25]]`); nulo sem sets ou com formato
/// inesperado.
List<(int, int)>? parseSetScores(Object? value) {
  if (value is! List) return null;
  final sets = <(int, int)>[];
  for (final set in value) {
    if (set is! List || set.length != 2) return null;
    final [a, b] = set;
    if (a is! num || b is! num) return null;
    sets.add((a.toInt(), b.toInt()));
  }
  return sets;
}

/// Como a partida terminou. Por enquanto, W.O. e desistência só no tênis.
enum ResultType {
  normal('normal', 'jogo'),
  walkover('walkover', 'W.O.'),
  retirement('retirement', 'desistência');

  const ResultType(this.key, this.label);

  /// Valor no banco.
  final String key;
  final String label;

  static ResultType fromKey(String? key) =>
      values.where((type) => type.key == key).firstOrNull ?? normal;
}

/// Como terminou e, no W.O. e na desistência, se o primeiro lado venceu.
typedef MatchOutcome = ({ResultType type, bool? firstWon});

/// Placar por período digitado no editor: os sets (ou quartos) e, no tênis, os
/// pontos dos tie-breaks (ver [Game.tieBreaks]) e como terminou.
typedef PeriodScores = ({
  List<(int, int)> sets,
  List<int?>? tieBreaks,
  MatchOutcome? outcome,
});

/// Colunas do placar por período para gravar. [first] e [second] são os nomes
/// dos lados no banco (`team` e `opponent`, ou `home` e `away`). Sem
/// [outcome] (vôlei e basquete), as colunas do W.O. não vão.
Map<String, dynamic> periodScoresToMap(
  PeriodScores? scores, {
  required String first,
  required String second,
}) {
  final sets = scores?.sets ?? const [];
  final outcome = scores?.outcome;
  final normal = outcome == null || outcome.type == ResultType.normal;
  return {
    'set_scores': sets.isEmpty ? null : setScoresToJson(sets),
    'tie_breaks': sets.isEmpty ? null : scores?.tieBreaks,
    // Sem sets e sem W.O. ou desistência: apaga o placar.
    if (sets.isEmpty && normal) ...{
      '${first}_score': null,
      '${second}_score': null,
    },
    if (outcome != null) ...{
      'result_type': outcome.type.key,
      'winner_side': normal
          ? null
          : outcome.firstWon!
          ? first
          : second,
    },
  };
}

/// "7-6(5), 6-3", "W.O." ou "6-3, 2-1, desistência"; nulo sem nada disso.
String? setsText(
  List<(int, int)>? sets,
  List<int?>? tieBreaks,
  ResultType type,
) {
  final parts = [
    for (final (index, set) in (sets ?? const <(int, int)>[]).indexed)
      setLabel(set, tieBreakOf(tieBreaks, index)),
    if (type != ResultType.normal) type.label,
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Tie-breaks do banco (`[5, null]`); nulo sem tie-breaks ou com formato
/// inesperado.
List<int?>? parseTieBreaks(Object? value) {
  if (value is! List) return null;
  if (value.any((points) => points != null && points is! num)) return null;
  return [for (final points in value) (points as num?)?.toInt()];
}

/// Pontos do tie-break do set [index] (0, 1…); nulo se não há.
int? tieBreakOf(List<int?>? tieBreaks, int index) =>
    tieBreaks != null && index < tieBreaks.length ? tieBreaks[index] : null;

/// "25-20" ou, com os pontos de quem perdeu o tie-break, "7-6(5)".
String setLabel((int, int) set, int? tieBreak) =>
    '${set.$1}-${set.$2}${tieBreak == null ? '' : '($tieBreak)'}';

/// Sets para gravar (`set_scores`).
List<List<int>> setScoresToJson(List<(int, int)> sets) => [
  for (final (a, b) in sets) [a, b],
];
