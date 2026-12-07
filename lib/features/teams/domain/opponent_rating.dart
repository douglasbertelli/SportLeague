import 'team_rating.dart';

/// Avaliação que um time recebeu de um adversário depois de um jogo: as
/// estrelas de cada critério e um comentário opcional, com o time que
/// avaliou. Tudo é público no perfil do time.
class OpponentRating {
  const OpponentRating({
    required this.gameId,
    required this.raterTeamId,
    required this.raterName,
    this.raterLogoUrl,
    this.playedAt,
    required this.scores,
    this.comment,
    this.updatedAt,
  });

  factory OpponentRating.fromMap(Map<String, dynamic> map) => OpponentRating(
    gameId: map['game_id'] as String,
    raterTeamId: map['rater_team_id'] as String,
    raterName: map['rater_name'] as String? ?? 'Time adversário',
    raterLogoUrl: map['rater_logo_url'] as String?,
    playedAt: switch (map['played_at']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
    scores: {
      for (final criterion in RatingCriterion.values)
        criterion: (map[criterion.column] as num).toInt(),
    },
    comment: switch (map['comment']) {
      final String text when text.trim().isNotEmpty => text,
      _ => null,
    },
    updatedAt: switch (map['updated_at']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
  );

  final String gameId;
  final String raterTeamId;
  final String raterName;
  final String? raterLogoUrl;

  /// Quando foi o jogo.
  final DateTime? playedAt;
  final Map<RatingCriterion, int> scores;
  final String? comment;
  final DateTime? updatedAt;

  /// Média dos critérios (1 a 5).
  double get average =>
      scores.values.fold(0, (sum, score) => sum + score) / scores.length;
}

/// Reputação do time: as médias das avaliações dos adversários.
class TeamReputation {
  TeamReputation(this.ratings);

  final List<OpponentRating> ratings;

  int get count => ratings.length;

  /// Média de um critério (1 a 5); nula sem avaliações.
  double? averageOf(RatingCriterion criterion) => ratings.isEmpty
      ? null
      : ratings.fold<int>(0, (sum, r) => sum + r.scores[criterion]!) /
            ratings.length;

  /// Nota de 0 a 10: a média das estrelas × 2. Nula sem avaliações.
  double? get score => ratings.isEmpty
      ? null
      : ratings.fold<double>(0, (sum, r) => sum + r.average) /
            ratings.length *
            2;
}
