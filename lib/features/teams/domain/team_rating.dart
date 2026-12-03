/// Critérios da avaliação de um time, cada um de 1 a 5 estrelas.
enum RatingCriterion {
  organization('Organização', 'organization'),
  punctuality('Pontualidade', 'punctuality'),
  fairPlay('Fair play', 'fair_play');

  const RatingCriterion(this.label, this.column);

  final String label;

  /// Coluna em `team_ratings`.
  final String column;
}

/// Avaliação de um time por um atleta dele: as estrelas de cada critério e
/// um comentário opcional. Tudo é público no perfil do time.
class TeamRating {
  const TeamRating({
    required this.profileId,
    required this.author,
    this.avatarUrl,
    required this.scores,
    this.comment,
    this.updatedAt,
  });

  factory TeamRating.fromMap(Map<String, dynamic> map) => TeamRating(
    profileId: map['profile_id'] as String,
    author: map['author'] as String? ?? 'Jogador',
    avatarUrl: map['avatar_url'] as String?,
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

  final String profileId;

  /// Apelido ou nome de quem avaliou.
  final String author;
  final String? avatarUrl;
  final Map<RatingCriterion, int> scores;
  final String? comment;
  final DateTime? updatedAt;

  /// Média dos critérios desta avaliação.
  double get average =>
      scores.values.fold(0, (sum, score) => sum + score) / scores.length;
}

/// Médias de todas as avaliações do time.
class TeamRatingSummary {
  TeamRatingSummary(this.ratings);

  final List<TeamRating> ratings;

  int get count => ratings.length;

  /// Média de um critério; nula sem avaliações.
  double? averageOf(RatingCriterion criterion) => ratings.isEmpty
      ? null
      : ratings.fold<int>(0, (sum, r) => sum + r.scores[criterion]!) /
            ratings.length;

  /// Média geral (de todos os critérios); nula sem avaliações.
  double? get overall => ratings.isEmpty
      ? null
      : ratings.fold<double>(0, (sum, r) => sum + r.average) / ratings.length;
}

/// "4,3" (uma casa, com vírgula).
String formatRating(double value) =>
    value.toStringAsFixed(1).replaceAll('.', ',');
