import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../domain/opponent_rating.dart';
import '../domain/team_rating.dart';

/// Avaliações entre adversários: depois do jogo, o dono de cada time avalia
/// o outro. Formam a reputação do time (nota de 0 a 10).
class OpponentRatingRepository {
  OpponentRatingRepository(this._client);

  final SupabaseClient _client;

  /// Avaliações que o time recebeu, das mais recentes para as mais antigas.
  Future<List<OpponentRating>> reputation(String teamId) async {
    final rows = await _client.rpc<List<dynamic>>(
      'team_reputation',
      params: {'p_team': teamId},
    );
    return [
      for (final row in rows)
        OpponentRating.fromMap(row as Map<String, dynamic>),
    ];
  }

  /// A avaliação que [raterTeamId] deu no jogo (para mudar); nula se ainda
  /// não avaliou.
  Future<({Map<RatingCriterion, int> scores, String? comment})?> mine({
    required String gameId,
    required String raterTeamId,
  }) async {
    final row = await _client
        .from('game_ratings')
        .select()
        .eq('game_id', gameId)
        .eq('rater_team_id', raterTeamId)
        .maybeSingle();
    if (row == null) return null;
    return (
      scores: {
        for (final criterion in RatingCriterion.values)
          criterion: (row[criterion.column] as num).toInt(),
      },
      comment: row['comment'] as String?,
    );
  }

  /// Cria ou muda a avaliação do adversário (o banco só aceita o dono do
  /// time, depois do jogo).
  Future<void> save({
    required String gameId,
    required String raterTeamId,
    required String ratedTeamId,
    required Map<RatingCriterion, int> scores,
    String? comment,
  }) => _client.from('game_ratings').upsert({
    'game_id': gameId,
    'rater_team_id': raterTeamId,
    'rated_team_id': ratedTeamId,
    for (final MapEntry(key: criterion, value: score) in scores.entries)
      criterion.column: score,
    'comment': switch (comment?.trim()) {
      final text? when text.isNotEmpty => text,
      _ => null,
    },
  });
}

final opponentRatingRepositoryProvider = Provider<OpponentRatingRepository>(
  (ref) => OpponentRatingRepository(ref.watch(supabaseClientProvider)),
);

/// Avaliações que o time recebeu dos adversários.
final teamReputationProvider = FutureProvider.autoDispose
    .family<List<OpponentRating>, String>(
      (ref, teamId) =>
          ref.watch(opponentRatingRepositoryProvider).reputation(teamId),
    );
